require "json"
require "fileutils"

module Triptych
  module Suno
    # Query + light manipulation layer over the suno-explorer JSON export.
    #
    # Read-side: filtering by liked/unlocked/tag/song, version grouping,
    # playlist membership, genre tallies, lyrics-stage heuristics.
    # Write-side: snapshots of compact state (likes, unlocks, playlist
    # membership) under media/suno_snapshots/ so exports can be diffed
    # over time — the export itself is never modified.
    #
    #   lib = Triptych::Suno::Library.new
    #   lib.liked.size                       # 348
    #   lib.song_rows(liked_only: true)      # per-song rollups
    #   lib.playlists                        # {playlist_id => {name:, clip_ids:}}
    #   lib.snapshot!                        # record state for later diff
    #   lib.diff_against_snapshot            # changes since last snapshot
    class Library
      # Title → song slug. Strips version/variant suffixes so a song's many
      # generations cluster under one name. Mirrors SunoIndex#normalize but
      # kept standalone — this service doesn't load the export twice.
      VERSION_SUFFIX = /
        \s*[-–—]\s*
        (?:
          s\d{1,3}[a-z]? | b\d+[a-z0-9]* | v\d+ | take\s?\d+ | remaster(?:ed)? |
          final\d* | alt\d* | edit | crop | speed | upsample(?:d)? |
          stem | extended | long | short | radio | mix\d*
        )[a-z0-9-]*
      \s*\z/ix

      PAREN_TRAILER = /\s*\((?:mashup|instrumental|edit|remix|cover|demo|version|ver\.?|alt|final|mix|v\d+)[^)]*\)\s*\z/i

      def self.song_slug(title)
        t = title.to_s.dup.strip
        t.sub!(PAREN_TRAILER, "") while t =~ PAREN_TRAILER
        t.sub!(VERSION_SUFFIX, "") while t =~ VERSION_SUFFIX
        t.gsub(/\s+/, " ").strip.downcase
      end

      attr_reader :export_meta

      def initialize(path: nil, db_path: nil)
        @path = path || Triptych.config.suno_export_path
        @db_path = db_path || Triptych.config.med_db_path
        raw = JSON.parse(File.read(@path))
        @clips = raw.fetch("clips", [])
        @export_meta = {
          path: @path,
          exported_at: raw["exportedAt"],
          version: raw["version"],
          clip_count: raw.dig("config", "clipCount") || @clips.size,
          liked_estimate: raw.dig("config", "liked", "totalEstimate"),
          settings: raw["settings"] || {}
        }
        @by_id = @clips.to_h { |c| [c["id"], c] }
      end

      # ── core queries ─────────────────────────────────────────────────

      def clips(**filters) = filter(@clips, **filters)
      def liked(**filters) = filter(@clips, **filters.merge(liked: true))
      def unlocked         = @clips.select { |c| c["is_download_unlocked"] }
      def find(id)         = @by_id[id]

      def filter(scope, liked: nil, unlocked: nil, tag: nil, song: nil, q: nil,
                 type: nil, stem: nil, instrumental: nil, has_lyrics: nil)
        scope.select do |c|
          next false if !liked.nil?       && c["is_liked"] != liked
          next false if !unlocked.nil?    && c["is_download_unlocked"] != unlocked
          next false if !type.nil?        && c.dig("metadata", "type") != type
          next false if !stem.nil?        && stem_clip?(c) != stem
          next false if !instrumental.nil? && instrumental?(c) != instrumental
          next false if !has_lyrics.nil?  && has_lyrics?(c) != has_lyrics
          next false if tag  && !tag_list(c).any? { |t| t.downcase.include?(tag.downcase) }
          next false if song && self.class.song_slug(c["title"]) != self.class.song_slug(song)
          next false if q    && ![c["title"], c.dig("metadata", "tags"), c["display_tags"], c.dig("metadata", "prompt")].compact.any? { |f| f.downcase.include?(q.downcase) }
          true
        end
      end

      # ── clip helpers ─────────────────────────────────────────────────

      def stem_clip?(c)      = !c.dig("metadata", "stem_from_id").nil?
      def instrumental?(c)   = !!c.dig("metadata", "make_instrumental") || c.dig("metadata", "prompt").to_s.strip.empty?
      def has_lyrics?(c)     = !c.dig("metadata", "prompt").to_s.strip.empty?
      def lyrics_updated?(c) = !!c.dig("metadata", "lyrics_updated") || !c.dig("metadata", "infill_lyrics").nil?
      def tag_list(c)        = c["display_tags"].to_s.split(",").map(&:strip).reject(&:empty?)

      # ── song grouping ────────────────────────────────────────────────

      # Rollup per song slug: versions, like/unlock/download state, genres,
      # lyric-stage signal. `catalog` = result of CatalogDb-backed lookup
      # (see #catalog_state) merged in by Report — pass nil to skip.
      def song_rows(liked_only: true, catalog: nil)
        scope = liked_only ? liked : @clips
        scope.reject { |c| stem_clip?(c) }
             .group_by { |c| self.class.song_slug(c["title"]) }
             .map { |slug, versions| song_row(slug, versions, catalog) }
             .sort_by { |r| [-r[:versions].size, r[:song]] }
      end

      def song_row(slug, versions, catalog = nil)
        versions = versions.sort_by { |c| c["created_at"].to_s }
        latest   = versions.last
        prompts  = versions.map { |c| c.dig("metadata", "prompt").to_s.gsub(/\s+/, " ").strip }.reject(&:empty?).uniq
        genres   = versions.flat_map { |c| tag_list(c) }.tally.sort_by { |_, n| -n }.map(&:first)
        cat      = catalog && catalog[slug]
        {
          song: slug,
          display: latest["title"].to_s.sub(VERSION_SUFFIX, "").sub(PAREN_TRAILER, ""),
          versions: versions,
          clips: versions.map { |c| c["id"] },
          liked_count: versions.count { |c| c["is_liked"] },
          unlocked_count: versions.count { |c| c["is_download_unlocked"] },
          instrumental: instrumental?(latest),
          lyric_versions: prompts.size,
          lyrics_revised: versions.any? { |c| lyrics_updated?(c) },
          genres: genres,
          model: latest["major_model_version"],
          created_first: versions.first["created_at"],
          created_last: latest["created_at"],
          downloaded: cat ? cat[:downloaded] : nil,
          stemmed: cat ? cat[:stemmed] : nil,
          entry_ids: cat ? cat[:entry_ids] : []
        }
      end

      # ── playlists ────────────────────────────────────────────────────

      # Playlist data is embedded in clip metadata (playlist_id +
      # playlist_clip_ids); there is no top-level playlists array in the
      # export. Names aren't exported — we only have ids + membership.
      def playlists
        @playlists ||= begin
          lists = {}
          @clips.each do |c|
            pid = c.dig("metadata", "playlist_id")
            next unless pid
            entry = (lists[pid] ||= { id: pid, clip_ids: [], member_clip_ids: [] })
            ids = Array(c.dig("metadata", "playlist_clip_ids"))
            entry[:clip_ids] |= ids
          end
          # resolve membership against clips present in this export
          lists.each_value do |pl|
            pl[:member_clip_ids] = pl[:clip_ids] & @by_id.keys
            pl[:members] = pl[:member_clip_ids].map { |id| @by_id[id] }.compact
            pl[:liked_members] = pl[:members].count { |c| c["is_liked"] }
          end
          lists
        end
      end

      # ── genre coverage ───────────────────────────────────────────────

      def genre_coverage(liked_only: true)
        scope = (liked_only ? liked : @clips).reject { |c| stem_clip?(c) }
        scope.flat_map { |c| tag_list(c) }.tally.sort_by { |_, n| -n }.to_h
      end

      # ── catalog.db join (download/stem state) ────────────────────────

      # { song_slug => { downloaded:, stemmed:, entry_ids: } }
      def catalog_state
        require_relative "../ingest/catalog_db"
        db = Triptych::Ingest::CatalogDb.new(db_path: @db_path)
        state = Hash.new { |h, k| h[k] = { downloaded: false, stemmed: false, entry_ids: [] } }
        db.db.execute(<<~SQL).each do |row|
          SELECT id, suno_id, type, title, metadata, parent_id
          FROM entries WHERE available = 1
        SQL
          title = row["title"].to_s
          meta  = (JSON.parse(row["metadata"] || "{}") rescue {})
          slug  = self.class.song_slug(meta["song"] || title)
          st    = state[slug]
          st[:entry_ids] << row["id"]
          st[:downloaded] ||= %w[song cover remix mashup].include?(row["type"])
          st[:stemmed]    ||= row["type"] == "stem"
        end
        db.close
        state
      rescue => e
        warn "Suno::Library#catalog_state: #{e.message}"
        {}
      end

      # ── snapshots + diff (track changes across exports) ──────────────

      def snapshot_dir
        File.join(Triptych.config.media_root, "suno_snapshots")
      end

      # Compact state worth diffing: likes, unlocks, playlist membership.
      def snapshot_state
        {
          exported_at: @export_meta[:exported_at],
          liked: liked.map { |c| { "id" => c["id"], "title" => c["title"] } }.reduce({}) { |h, c| h.merge(c) },
          unlocked: unlocked.map { |c| c["id"] },
          playlists: playlists.transform_values { |pl| pl[:clip_ids].sort },
          clip_titles: @clips.to_h { |c| [c["id"], c["title"]] }
        }
      end

      def snapshot!
        FileUtils.mkdir_p(snapshot_dir)
        path = File.join(snapshot_dir, "#{Time.now.utc.strftime('%Y%m%d-%H%M%S')}.json")
        File.write(path, JSON.pretty_generate(snapshot_state))
        path
      end

      def snapshots
        Dir.glob(File.join(snapshot_dir, "*.json")).sort
      end

      def latest_snapshot
        (p = snapshots.last) && JSON.parse(File.read(p))
      end

      # Changes since the most recent snapshot (or an explicit path).
      def diff_against_snapshot(snapshot_path = nil)
        snap = snapshot_path ? JSON.parse(File.read(snapshot_path)) : latest_snapshot
        return nil unless snap

        cur = snapshot_state
        prev_liked = snap.fetch("liked", {})
        cur_liked  = cur[:liked]
        prev_pl    = snap.fetch("playlists", {})

        playlist_diffs = (prev_pl.keys | cur[:playlists].keys).filter_map do |pid|
          before = Array(prev_pl[pid]); after = cur[:playlists][pid] || []
          added   = after - before
          removed = before - after
          next if added.empty? && removed.empty?
          { playlist_id: pid, added: added, removed: removed,
            added_titles: added.map { |id| cur[:clip_titles][id] || snap.dig("clip_titles", id) },
            removed_titles: removed.map { |id| snap.dig("clip_titles", id) || cur[:clip_titles][id] } }
        end

        {
          since: snap["exported_at"],
          current: cur[:exported_at],
          liked_added:   (cur_liked.keys - prev_liked.keys).map { |id| { id: id, title: cur_liked[id] } },
          liked_removed: (prev_liked.keys - cur_liked.keys).map { |id| { id: id, title: prev_liked[id] } },
          unlocked_added:   cur[:unlocked] - Array(snap["unlocked"]),
          unlocked_removed: Array(snap["unlocked"]) - cur[:unlocked],
          playlist_changes: playlist_diffs
        }
      end
    end
  end
end
