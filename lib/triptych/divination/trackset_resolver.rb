require 'json'
require 'sqlite3'

module Triptych
  module Divination
    class TracksetResolver
      FULL_MIX_TYPES = %w[song cover remix mashup].freeze

      def initialize(db_path: nil)
        @db_path = db_path || Triptych.config.med_db_path
      end

      def resolve(pool_query)
        sql, params = build_query(pool_query)
        rows = execute(sql, params)
        tracks = rows.map { |row| format_track(row) }
        apply_energy_filter(tracks, pool_query[:energy])
      end

      def resolve_for_phase(pool_query, phase)
        phase_query = pool_query.dup
        phase_query[:energy] ||= {}
        case phase
        when :opening
          phase_query[:energy][:max] = 0.5
        when :climax
          phase_query[:energy][:min] = 0.7
        when :resolution
          phase_query[:energy][:max] = 0.4
        end
        resolve(phase_query)
      end

      def count(pool_query)
        sql, params = build_query(pool_query, count_only: true)
        rows = execute(sql, params)
        rows.dig(0, 'count') || rows.dig(0, 0) || 0
      end

      private

      def db
        @db ||= SQLite3::Database.new(@db_path, readonly: true)
        @db.results_as_hash = true
        @db.busy_timeout = 5000
        @db
      end

      def execute(sql, params)
        db.execute(sql, params)
      rescue SQLite3::BusyException
        sleep 0.1
        retry
      end

      def build_query(query, count_only: false)
        conditions = []
        params = []

        conditions << "(type IN (#{FULL_MIX_TYPES.map { '?' }.join(',')}))"
        params.concat(FULL_MIX_TYPES)

        conditions << "(bpm_source = ?)"
        params << 'librosa'

        conditions << "(file_path IS NOT NULL)"
        conditions << "(available = 1)"

        conditions << "(json_extract(metadata, '$.dedup_status') IS NULL OR json_extract(metadata, '$.dedup_status') != 'duplicate')"

        if query[:require_vocal]
          conditions << "(
            type != 'stem'
            AND EXISTS (
              SELECT 1 FROM entries AS stem
              WHERE stem.type = 'stem'
              AND stem.parent_id = entries.id
              AND json_extract(stem.lineage, '$.stem_type_group_name') IN ('Vocals', 'Backing_Vocals')
            )
          )"
        end

        if query[:prefer_instrumental]
          conditions << "(
            NOT EXISTS (
              SELECT 1 FROM entries AS stem
              WHERE stem.type = 'stem'
              AND stem.parent_id = entries.id
              AND json_extract(stem.lineage, '$.stem_type_group_name') IN ('Vocals', 'Backing_Vocals')
            )
          )"
        end

        # Energy filtering requires reading transient map JSON files.
        # TODO: extract energy into a DB column during analysis for SQL-level filtering.
        # For now, energy filtering is applied post-query in resolve().

        if query[:time_signature]
          conditions << "(time_signature = ?)"
          params << query[:time_signature].to_s
        end

        if query[:exclude_time_signatures]
          excluded = Array(query[:exclude_time_signatures]).map { |ts| "time_signature != ?" }
          conditions << "(#{excluded.join(' AND ')})"
          Array(query[:exclude_time_signatures]).each { |ts| params << ts.to_s }
        end

        if query[:tempo] && query[:tempo][:min]
          conditions << "(bpm >= ?)"
          params << query[:tempo][:min].to_f
        end

        if query[:tempo] && query[:tempo][:max]
          conditions << "(bpm <= ?)"
          params << query[:tempo][:max].to_f
        end

        if query[:tempo] && query[:tempo][:tightness]
          tightness = query[:tempo][:tightness].to_f
          if query[:anchor_bpm]
            conditions << "(bpm BETWEEN ? AND ?)"
            params << (query[:anchor_bpm] * (1 - tightness))
            params << (query[:anchor_bpm] * (1 + tightness))
          end
        end

        if query[:works]&.any?
          work_conditions = query[:works].map do |work|
            "(title LIKE ? OR json_extract(lineage, '$.cover_of') LIKE ?)"
          end.join(' OR ')
          conditions << "(#{work_conditions})"
          query[:works].each do |work|
            params << "%#{work}%"
            params << "%#{work}%"
          end
        end

        select_clause = count_only ? "COUNT(*) as count" : <<~SQL
          id, suno_id, type, title, artist, bpm, bpm_source, time_signature,
          duration_seconds, file_path, transient_map_path,
          lineage, metadata
        SQL

        order = count_only ? "" : "ORDER BY type, bpm, title LIMIT 200"

        sql = "SELECT #{select_clause} FROM entries WHERE #{conditions.join(' AND ')} #{order}"
        [sql, params]
      end

      def format_track(row)
        lineage = row['lineage'] ? JSON.parse(row['lineage']) :({})
        metadata = row['metadata'] ? JSON.parse(row['metadata']) :({})

        {
          id: row['id'],
          suno_id: row['suno_id'],
          type: row['type'],
          title: row['title'],
          artist: row['artist'],
          bpm: row['bpm'],
          time_signature: row['time_signature'] || '4/4',
          duration: row['duration_seconds'],
          file_path: row['file_path'],
          transient_map_path: row['transient_map_path'],
          has_vocal_stems: lineage_has_vocals?(lineage),
          dedup_status: metadata['dedup_status'],
          lineage: lineage
        }
      end

      def lineage_has_vocals?(lineage)
        return false unless lineage['stem_type_group_name']
        %w[Vocals Backing_Vocals].include?(lineage['stem_type_group_name'])
      end

      def apply_energy_filter(tracks, energy)
        return tracks unless energy && (energy[:min] || energy[:max])

        tracks.select do |track|
          energy_val = read_energy_from_map(track[:transient_map_path])
          next false if energy_val.nil?
          if energy[:min] && energy_val < energy[:min]
            next false
          end
          if energy[:max] && energy_val > energy[:max]
            next false
          end
          true
        end
      end

      def read_energy_from_map(map_path)
        return nil unless map_path && File.exist?(map_path)
        data = JSON.parse(File.read(map_path))
        data['energy'] || data.dig('band_stats', 'overall', 'onset_density')
      rescue JSON::ParserError, Errno::ENOENT
        nil
      end
    end
  end
end
