require "json"
require "sqlite3"

module Triptych
  module Ingest
    class MedSync
      def med_db_path
        Triptych.config.med_db_path
      end

      FULL_MIX_TYPES = %w[song cover remix mashup].freeze

      STEM_ROLE_MAP = {
        "Vocals"          => "lead_vocals",
        "Backing_Vocals"  => "backing_vocals",
        "Drums"           => "drums",
        "Bass"            => "bass",
        "Guitar"          => "guitar",
        "Keyboard"        => "keys",
        "Synth"           => "synth",
        "Percussion"      => "perc",
        "Brass"           => "brass",
        "Strings"         => "strings",
        "Woodwinds"       => "woodwinds",
        "FX"              => "fx",
        "Instrumental"    => "other"
      }.freeze

      VOCAL_ROLES = %w[lead_vocals backing_vocals].freeze

      attr_reader :stats

      def initialize(db_path: nil)
        @db_path = db_path || med_db_path
        @stats = Hash.new(0)
      end

      def call(since: nil)
        raise "MED catalog.db not found at #{@db_path}" unless File.exist?(@db_path)

        db = SQLite3::Database.new(@db_path, readonly: true)
        db.results_as_hash = true
        db.busy_timeout = 5000

        rows = query_entries(db, since: since)
        db.close

        rows.each do |row|
          sync_entry(row)
        end

        @stats
      end

      private

      def query_entries(db, since: nil)
        conditions = ["available = 1"]
        params = []

        conditions << "(json_extract(metadata, '$.dedup_status') IS NULL OR json_extract(metadata, '$.dedup_status') != 'duplicate')"
        conditions << "file_path IS NOT NULL"

        if since
          conditions << "updated_at > ?"
          params << since
        end

        sql = "SELECT * FROM entries WHERE #{conditions.join(' AND ')} ORDER BY type, title"
        db.execute(sql, params)
      end

      def sync_entry(row)
        entry_type = row["type"]

        if FULL_MIX_TYPES.include?(entry_type)
          sync_take(row)
        elsif entry_type == "stem"
          sync_stem(row)
        else
          @stats[:skipped_unknown_type] += 1
        end
      end

      def sync_take(row)
        lineage = parse_json(row["lineage"])
        metadata = parse_json(row["metadata"])

        work = find_or_create_work(row, lineage)
        cohort = find_or_create_style_cohort(row)

        take = Triptych::Take.find_or_initialize_by(med_entry_id: row["id"])
        take.assign_attributes(
          work: work,
          style_cohort: cohort,
          suno_id: row["suno_id"],
          kind: row["type"],
          duration_seconds: row["duration_seconds"],
          bpm: row["bpm"],
          bpm_source: row["bpm_source"],
          key_signature: row["key_signature"],
          transient_map_path: row["transient_map_path"],
          master_path: row["file_path"],
          segment_status: take.new_record? ? "pending" : take.segment_status,
          capabilities: derive_capabilities(row, lineage)
        )
        take.save! if take.changed?
        @stats[:takes_synced] += 1
      end

      def sync_stem(row)
        lineage = parse_json(row["lineage"])
        parent_med_id = lineage["stem_from_id"]

        unless parent_med_id
          @stats[:stems_no_parent] += 1
          return
        end

        parent_take = find_parent_take(parent_med_id)
        unless parent_take
          @stats[:stems_parent_missing] += 1
          return
        end

        role = STEM_ROLE_MAP[lineage["stem_type_group_name"]] || "other"
        bus = VOCAL_ROLES.include?(role) ? "vocal" : "instrument"

        stem = Triptych::Stem.find_or_initialize_by(
          take: parent_take,
          role: role
        )
        if stem.new_record?
          # Re-home a stem row for this same catalog file that a previous
          # sync attached to a stale-generation take (same suno_id, old
          # catalog generation) instead of the current parent take.
          if (stray = Triptych::Stem.find_by(role: role, file_path: row["file_path"]))
            stray.take = parent_take
            stem = stray
          end
        end
        stem.assign_attributes(
          file_path: row["file_path"],
          bus: bus,
          duration_seconds: row["duration_seconds"],
          default_gain: 1.0
        )
        stem.save! if stem.changed?

        # A take with synced stems has multitrack available
        caps = parent_take.capabilities || {}
        unless caps["multitrack"]
          parent_take.update(capabilities: caps.merge("multitrack" => true))
        end

        @stats[:stems_synced] += 1
      end

      # stem_from_id can be a catalog entry id or a suno_id. Resolve it
      # against the catalog being synced first so stems attach to the
      # current generation of takes — several takes can share one suno_id
      # across catalog generations (fresh rebuild vs. legacy rows).
      def find_parent_take(parent_ref)
        live_entry_id = query_live_entry_id(parent_ref)
        if live_entry_id && (take = Triptych::Take.find_by(med_entry_id: live_entry_id))
          return take
        end

        Triptych::Take.find_by(suno_id: parent_ref) ||
          Triptych::Take.find_by(med_entry_id: parent_ref)
      end

      def query_live_entry_id(ref)
        db = SQLite3::Database.new(@db_path, readonly: true)
        db.get_first_value(
          "SELECT id FROM entries WHERE (id = ? OR suno_id = ?) LIMIT 1",
          ref, ref
        )
      ensure
        db&.close
      end

      def find_or_create_work(row, lineage)
        archetype = derive_archetype(row, lineage)
        song_name = derive_song_name(row)
        display_title = song_name || row["title"].to_s.gsub(/ \(.*\)$/, "")

        return Triptych::Work.find_or_create_by!(archetype_key: archetype) do |w|
          w.slug = slugify(archetype)
          w.title = display_title
          w.tags = []
        end
      end

      def derive_archetype(row, lineage)
        cover_of = lineage["cover_of"]
        mashup_of = lineage["mashup_of"]

        if cover_of.present?
          parent = query_med_entry(cover_of)
          return parent["title"]&.downcase&.gsub(/[^a-z0-9]+/, "-")&.gsub(/^-|-$/, "") || slugify(row["title"])
        end

        if mashup_of.present?
          return slugify(row["title"])
        end

        song_name = derive_song_name(row)
        song_name ? slugify(song_name) : slugify(row["title"])
      end

      def derive_song_name(row)
        metadata = parse_json(row["metadata"])
        return metadata["song"] if metadata["song"].present?

        path = row["file_path"].to_s
        basename = File.basename(path, ".*")

        if basename =~ /^([A-C]\d+)-(.+)-([A-C]\d+)-[a-f0-9]+$/
          return $2
        end

        title = row["title"].to_s
        if title =~ /^([A-C]\d+)-(.+)-([A-C]\d+)$/ || title =~ /^([A-C]\d+)-(.+)$/ || title =~ /^(.+)-([A-C]\d+)$/
          return $2
        end

        nil
      end

      def find_or_create_style_cohort(row)
        cohort_name = derive_cohort_name(row)
        return nil unless cohort_name

        Triptych::StyleCohort.find_or_create_by!(slug: slugify(cohort_name)) do |c|
          c.name = cohort_name
          c.descriptors = []
        end
      end

      def derive_cohort_name(row)
        path = row["file_path"].to_s
        return nil if path.empty?

        parts = path.split("/")
        parts.each do |part|
          if part.match?(/^[A-C]\d+$/)
            return part
          end
        end
        nil
      end

      def derive_capabilities(row, lineage)
        has_file = row["file_path"].present?
        {
          "masters" => has_file,
          "split_track" => false,
          "multitrack" => false
        }
      end

      def query_med_entry(med_id)
        return @med_cache ||= {} if @med_cache&.key?(med_id)
        @med_cache ||= {}

        db = SQLite3::Database.new(@db_path, readonly: true)
        db.results_as_hash = true
        row = db.execute("SELECT * FROM entries WHERE id = ? LIMIT 1", med_id).first
        db.close

        @med_cache[med_id] = row || {}
      end

      def parse_json(raw)
        return {} if raw.nil? || raw.empty?
        JSON.parse(raw)
      rescue JSON::ParserError
        {}
      end

      def slugify(str)
        str.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/^-|-$/, "")
      end
    end
  end
end
