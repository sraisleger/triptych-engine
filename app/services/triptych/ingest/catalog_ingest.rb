require "json"
require "fileutils"

module Triptych
  module Ingest
    # Walks data/CATALOG and (re)builds Triptych's catalog.db.
    #
    # CATALOG layout (2026-11-17 conventions — folder position is meaning):
    #
    #   CATALOG/
    #     ALBUMS/<ALBUM NAME>/<Song Title>/<master files>      → type "song", variant release
    #     ALBUMS/<ALBUM NAME>/<Song Title>/stems/<N Role>.wav  → type "stem", role-parsed lineage
    #     ALTS/<Song Title>/<alt files>                        → type "song", variant alt
    #     STEMS/<Song Title>/<N Role>.wav                      → legacy top-level stems (still read)
    #
    # - Album dirs without audio files are planned tracklist placeholders — skipped.
    # - One release master per song folder is flagged metadata.release_master (best format).
    # - ALTS entries relate to the release entry via `variant_of` when it exists.
    # - Stems get lineage.stem_type_group_name (MED-compatible groups) and
    #   lineage.stem_from_id (parent's suno_id when matched, else parent entry id);
    #   lineage.parent_entry_id always carries the catalog entry id.
    # - Dedup by file_hash (SHA-256): identical files merge into the first entry.
    # - Suno matching via SunoIndex: sets suno_id + suno_* metadata on matches.
    # - Non-audio files (reapeaks, RPP, zip, etc.) are skipped and counted.
    #
    # Non-destructive: reads CATALOG, writes only catalog.db. Idempotent by
    # hash — re-running after new files are added only adds the new entries.
    class CatalogIngest
      STEM_ROLE_MAP = {
        "lead vocals"    => "Vocals",
        "backing vocals" => "Backing_Vocals",
        "drums"          => "Drums",
        "bass"           => "Bass",
        "guitar"         => "Guitar",
        "keyboard"       => "Keyboard",
        "keys"           => "Keyboard",
        "synth"          => "Synth",
        "percussion"     => "Percussion",
        "strings"        => "Strings",
        "brass"          => "Brass",
        "woodwinds"      => "Woodwinds",
        "other"          => "Instrumental",
        "instrumental"   => "Instrumental",
        "fx"             => "FX"
      }.freeze

      FORMAT_RANK = {
        ".wav" => 4, ".aiff" => 4, ".flac" => 3,
        ".mp3" => 2, ".m4a" => 2, ".aac" => 2, ".ogg" => 2, ".opus" => 2
      }.freeze

      attr_reader :stats

      def initialize(db_path: nil, suno_export: nil, prober: Prober.new)
        @db = CatalogDb.new(db_path: db_path)
        @suno = suno_export ? SunoIndex.new(suno_export) : nil
        @prober = prober
        @stats = Hash.new(0)
        @songs = {} # normalized song key => { id:, title:, albums:, files:, stems:, suno_clip:, id_is_stub: }
      end

      # catalog_root: path containing ALBUMS/ ALTS/ STEMS/
      def call(catalog_root:)
        @root = File.expand_path(catalog_root)
        raise "catalog root not found: #{@root}" unless Dir.exist?(@root)

        ingest_albums(File.join(@root, "ALBUMS"))
        flag_release_masters
        ingest_alts(File.join(@root, "ALTS"))
        ingest_stems(File.join(@root, "STEMS")) # legacy top-level dir; no-op if absent
        apply_suno_matches
        @db.close
        @stats
      end

      private

      # ── ALBUMS/<album>/<song>/<files> + <song>/stems/<files> ──

      def ingest_albums(albums_dir)
        return unless Dir.exist?(albums_dir)

        each_dir(albums_dir) do |album_path|
          album = File.basename(album_path)
          each_dir(album_path) do |song_path|
            song = File.basename(song_path)
            next if song.casecmp("stems").zero? # stray STEMS dir inside an album is not a song

            files = audio_files(song_path)
            @stats[:album_dirs_empty] += 1 if files.empty?

            folder_entries = []
            files.each do |file|
              entry_id = insert_audio(file,
                type: "song",
                title: song,
                metadata: {
                  song: song,
                  album: album,
                  variant: "release",
                  catalog_group: "ALBUMS"
                })
              next unless entry_id

              folder_entries << { path: file, entry_id: entry_id }
              register_song(song, entry_id, album)[:files] << { path: file, entry_id: entry_id }
              @stats[:release_files] += 1
            end

            ingest_song_stems(song_path, song, album, folder_entries)
          end
        end
      end

      # Stems live inside the song folder as stems/ — parented to the
      # folder's own best-format master (or a stub when the folder has no
      # master yet). Non-recursive: nested exports/zips under stems/ are
      # ignored by audio_files.
      def ingest_song_stems(song_path, song, album, folder_entries)
        stems_dir = File.join(song_path, "stems")
        return unless Dir.exist?(stems_dir)

        parent_id =
          if folder_entries.any?
            best = folder_entries.max_by { |f| FORMAT_RANK.fetch(File.extname(f[:path]).downcase, 0) }
            best[:entry_id]
          else
            (@songs[song_key(song)] || register_song(song, create_stub_parent(song), album, stub: true))[:id]
          end

        audio_files(stems_dir).each do |file|
          entry_id = insert_stem(file, song: song, album: album, parent_id: parent_id)
          @songs[song_key(song)][:stems] << entry_id if entry_id
        end
      end

      def insert_stem(file, song:, album:, parent_id:)
        position, role = parse_stem_name(File.basename(file))
        group = STEM_ROLE_MAP[role.to_s.downcase] || "Instrumental"

        entry_id = insert_audio(file,
          type: "stem",
          title: "#{song} — #{role}",
          parent_id: parent_id,
          lineage: {
            stem_from_id: parent_id,
            parent_entry_id: parent_id,
            stem_type_group_name: group,
            stem_label: role,
            stem_position: position
          },
          metadata: {
            song: song,
            album: album,
            variant: "stem",
            catalog_group: "STEMS",
            stem_role: role,
            stem_position: position
          })
        return nil unless entry_id

        @db.add_relationship(parent_id: parent_id, child_id: entry_id, relation: "stem_of")
        @stats[:stems] += 1
        @stats[:stems_unmapped_role] += 1 if role && STEM_ROLE_MAP[role.downcase].nil?
        entry_id
      end

      # One file per song gets release_master=true (prefer wav > flac > mp3).
      def flag_release_masters
        masters = 0
        @songs.each_value do |s|
          next if s[:files].empty?
          best = s[:files].max_by { |f| FORMAT_RANK.fetch(File.extname(f[:path]).downcase, 0) }
          entry = @db.find(best[:entry_id])
          next unless entry
          meta = entry[:metadata].merge(release_master: true)
          @db.update(best[:entry_id], metadata: meta)
          masters += 1
        end
        @stats[:release_masters] = masters
      end

      # ── ALTS/<song>/<files> ────────────────────────────

      def ingest_alts(alts_dir)
        return unless Dir.exist?(alts_dir)

        each_dir(alts_dir) do |song_path|
          song = File.basename(song_path)
          parent = @songs[song_key(song)]
          audio_files(song_path).each do |file|
            entry_id = insert_audio(file,
              type: "song",
              title: song,
              metadata: {
                song: song,
                variant: "alt",
                catalog_group: "ALTS",
                alt_filename: File.basename(file)
              })
            next unless entry_id

            if parent
              @db.add_relationship(parent_id: parent[:id], child_id: entry_id, relation: "variant_of")
            else
              register_song(song, entry_id, nil)
              @stats[:alts_no_release] += 1
            end
            @stats[:alt_files] += 1
          end
        end
      end

      # ── STEMS/<song>/<N Role>.wav ──────────────────────

      # Legacy flat STEMS/<song>/ dir — kept for old-layout catalog roots.
      def ingest_stems(stems_dir)
        return unless Dir.exist?(stems_dir)

        each_dir(stems_dir) do |song_path|
          song = File.basename(song_path)
          parent = @songs[song_key(song)] || register_song(song, create_stub_parent(song), nil, stub: true)

          audio_files(song_path).each do |file|
            entry_id = insert_stem(file, song: song, album: nil, parent_id: parent[:id])
            @songs[song_key(song)][:stems] << entry_id if entry_id
          end
        end
      end

      # ── Suno matching ──────────────────────────────────

      def apply_suno_matches
        return unless @suno

        @songs.each do |key, s|
          m = @suno.match(s[:title] || key)
          next unless m.found?

          clip = m.clip
          s[:suno_clip] = clip
          enrich_entry(s[:id], clip, m.confidence)
          @stats[:"suno_#{m.confidence}"] += 1

          # Stems: match Suno stem clips by parent + group name.
          # Track stems explicitly — they may hang off a folder-level
          # parent (album master) rather than the song's primary entry.
          s[:stems].filter_map { |id| @db.find(id) }.each do |stem|
            group = stem.dig(:lineage, :stem_type_group_name)
            stem_clip = @suno.stem_match(clip["id"], group)
            if stem_clip
              @db.update(stem[:id],
                suno_id: stem_clip["id"],
                lineage: stem[:lineage].merge(stem_from_id: clip["id"]),
                match_confidence: "suno-stem",
                match_method: "suno_index")
              @stats[:suno_stems] += 1
            else
              @db.update(stem[:id],
                lineage: stem[:lineage].merge(stem_from_id: clip["id"]))
            end
          end
        end

        @stats[:suno_unmatched] = @songs.size -
          [@stats[:suno_exact], @stats[:suno_multi], @stats[:suno_fuzzy], @stats[:suno_fuzzy_multi]].sum
      end

      def enrich_entry(entry_id, clip, confidence)
        entry = @db.find(entry_id)
        return unless entry

        md = clip["metadata"] || {}
        @db.update(entry_id,
          suno_id: clip["id"],
          match_confidence: confidence,
          match_method: "suno_index",
          metadata: entry[:metadata].merge(
            suno_title: clip["title"],
            suno_model: clip["model_name"],
            suno_tags: md["tags"],
            suno_prompt: md["prompt"],
            suno_claimed_bpm: md["bpm"],
            suno_duration: md["duration"],
            suno_has_vocal: md["has_vocal"],
            suno_candidates: nil
          ).compact)
      end

      # ── Insert helpers ─────────────────────────────────

      # Returns entry id, or nil when skipped (dup handled, non-audio, error).
      def insert_audio(path, type:, title:, parent_id: nil, metadata: {}, lineage: {})
        hash = @prober.file_hash(path)
        if hash && (existing = @db.find_by_hash(hash))
          merged = (existing[:metadata][:duplicate_filenames] || []) + [path]
          @db.update(existing[:id], metadata: existing[:metadata].merge(duplicate_filenames: merged))
          @stats[:duplicates] += 1
          return nil
        end

        probe = @prober.probe(path)
        unless probe[:ok]
          @stats[:probe_failures] += 1
          @stats[:stash] += 1
          return nil
        end

        @db.insert(
          type: type,
          title: title,
          source: "catalog",
          file_path: path,
          file_hash: hash,
          file_size: File.size(path),
          duration_seconds: probe[:duration],
          format: probe[:format_name],
          sample_rate: probe[:sample_rate],
          bit_depth: probe[:bit_depth],
          bpm: probe[:bpm],
          bpm_source: probe[:bpm] ? "tag" : nil,
          key_signature: probe[:key_signature],
          storage_tier: "hot",
          storage_path: path,
          available: 1,
          parent_id: parent_id,
          metadata: metadata.merge(
            original_filename: File.basename(path),
            channels: probe[:channels],
            codec: probe[:codec],
            probe_tags: (probe[:tags] || {}).transform_keys(&:to_s)
          ),
          lineage: lineage
        )
      end

      # Song registry — keyed on a normalized slug so "Absolution" (album)
      # and "absolution" (alts/stems) resolve to the same song. `id` is the
      # song's primary entry — a real file entry replaces a stub so Suno
      # enrichment and take sync never anchor to a file-less row.
      def register_song(song, entry_id, album, stub: false)
        s = (@songs[song_key(song)] ||= {
          id: entry_id, title: song, albums: [], files: [], stems: [],
          suno_clip: nil, id_is_stub: stub
        })
        if !stub && s[:id_is_stub]
          s[:id] = entry_id
          s[:id_is_stub] = false
        end
        s[:albums] << album if album && !s[:albums].include?(album)
        s
      end

      def song_key(song)
        song.to_s.downcase.gsub(/[^a-z0-9]+/, "_").gsub(/\A_|_\z/, "")
      end

      # Metadata-only parent entry for songs that have stems/alts but no
      # release master yet (file_path NULL → MedSync skips, but stems
      # still get a resolvable parent_entry_id).
      def create_stub_parent(song)
        @stats[:stub_parents] += 1
        @db.insert(
          type: "song",
          title: song,
          source: "catalog",
          storage_tier: "hot",
          available: 1,
          metadata: { song: song, variant: "release", stub: true }
        )
      end

      # ── File walking ───────────────────────────────────

      def each_dir(path, &block)
        Dir.children(path).sort.each do |name|
          full = File.join(path, name)
          block.call(full) if File.directory?(full) && !name.start_with?(".")
        end
      end

      def audio_files(dir)
        Dir.children(dir).sort.filter_map do |name|
          next if name.start_with?(".")
          full = File.join(dir, name)
          next unless File.file?(full)
          if @prober.audio?(full)
            full
          else
            @stats[:skipped_non_audio] += 1
            nil
          end
        end
      end

      # "4 Guitar.wav" → [4, "Guitar"]; no number → [nil, basename]
      def parse_stem_name(basename)
        name = File.basename(basename, ".*")
        if name =~ /\A(\d+)\s+(.+)\z/
          [::Regexp.last_match(1).to_i, ::Regexp.last_match(2).strip]
        else
          [nil, name]
        end
      end
    end
  end
end
