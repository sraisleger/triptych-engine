require "sqlite3"
require "json"
require "securerandom"
require "fileutils"

module Triptych
  module Ingest
    # SQLite catalog index for Triptych's media catalog.
    #
    # Faithful port of vendor/MED/config/database.rb (CatalogDB). The schema
    # is kept identical — TracksetResolver and MedSync already read this
    # format, so a new catalog.db stays fully compatible. `time_signature`
    # is folded into SCHEMA (it was an ALTER migration in MED); MIGRATIONS
    # is retained so an existing MED-derived file still upgrades cleanly.
    class CatalogDb
      SCHEMA = <<~SQL
        CREATE TABLE IF NOT EXISTS entries (
          id TEXT PRIMARY KEY,
          type TEXT NOT NULL,
          title TEXT,
          artist TEXT,
          source TEXT DEFAULT 'feed',
          file_path TEXT,
          file_hash TEXT,
          file_size INTEGER,
          duration_seconds REAL,
          format TEXT,
          sample_rate INTEGER,
          bit_depth INTEGER,
          bpm REAL,
          bpm_source TEXT,
          key_signature TEXT,
          storage_tier TEXT DEFAULT 'hot',
          storage_path TEXT,
          available INTEGER DEFAULT 1,
          in_use_by TEXT,
          parent_id TEXT,
          metadata TEXT DEFAULT '{}',
          suno_id TEXT,
          alt_ids TEXT DEFAULT '[]',
          lineage TEXT DEFAULT '{}',
          transient_map_path TEXT,
          match_confidence TEXT,
          match_method TEXT,
          time_signature TEXT,
          created_at TEXT DEFAULT (datetime('now')),
          updated_at TEXT DEFAULT (datetime('now'))
        );

        CREATE TABLE IF NOT EXISTS relationships (
          parent_id TEXT NOT NULL,
          child_id TEXT NOT NULL,
          relation TEXT NOT NULL,
          position INTEGER DEFAULT 0,
          PRIMARY KEY (parent_id, child_id, relation)
        );

        CREATE INDEX IF NOT EXISTS idx_entries_type ON entries(type);
        CREATE INDEX IF NOT EXISTS idx_entries_hash ON entries(file_hash);
        CREATE INDEX IF NOT EXISTS idx_entries_parent ON entries(parent_id);
        CREATE INDEX IF NOT EXISTS idx_entries_available ON entries(available);
        CREATE INDEX IF NOT EXISTS idx_entries_storage_tier ON entries(storage_tier);
        CREATE INDEX IF NOT EXISTS idx_entries_suno_id ON entries(suno_id);
        CREATE INDEX IF NOT EXISTS idx_relationships_parent ON relationships(parent_id);
      SQL

      # Columns added after initial schema — applied via ALTER for existing DBs
      MIGRATIONS = [
        { column: "suno_id",           type: "TEXT" },
        { column: "alt_ids",           type: "TEXT DEFAULT '[]'" },
        { column: "lineage",           type: "TEXT DEFAULT '{}'" },
        { column: "transient_map_path", type: "TEXT" },
        { column: "bpm_source",        type: "TEXT" },
        { column: "match_confidence",  type: "TEXT" },
        { column: "match_method",      type: "TEXT" },
        { column: "time_signature",    type: "TEXT" },
      ].freeze

      attr_reader :db_path

      def initialize(db_path: nil)
        @db_path = db_path || Triptych.config.med_db_path
      end

      def db
        @db ||= begin
          FileUtils.mkdir_p(File.dirname(db_path))
          connection = SQLite3::Database.new(db_path)
          connection.results_as_hash = true
          connection.busy_timeout = 5000
          connection.execute_batch(SCHEMA)
          migrate!(connection)
          connection
        end
      end

      def migrate!(connection)
        existing = connection.execute("PRAGMA table_info(entries)").map { |r| r["name"] }
        MIGRATIONS.each do |m|
          next if existing.include?(m[:column])
          connection.execute("ALTER TABLE entries ADD COLUMN #{m[:column]} #{m[:type]}")
        end
      end

      def close
        @db&.close
        @db = nil
      end

      # Wipe all rows, keep schema. Returns self for chaining.
      def clear!
        db.execute("DELETE FROM relationships")
        db.execute("DELETE FROM entries")
        db.execute("VACUUM")
        self
      end

      # ── CRUD ──────────────────────────────────────────

      def insert(attrs)
        id = attrs[:id] || SecureRandom.uuid
        sql = <<~SQL
          INSERT INTO entries (id, type, title, artist, source, file_path, file_hash,
            file_size, duration_seconds, format, sample_rate, bit_depth, bpm,
            bpm_source, key_signature, storage_tier, storage_path, available, in_use_by,
            parent_id, metadata, suno_id, alt_ids, lineage, transient_map_path,
            match_confidence, match_method)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL
        db.execute(sql, [id, attrs[:type], attrs[:title], attrs[:artist],
                   attrs[:source] || "catalog", attrs[:file_path], attrs[:file_hash],
                   attrs[:file_size], attrs[:duration_seconds], attrs[:format],
                   attrs[:sample_rate], attrs[:bit_depth], attrs[:bpm],
                   attrs[:bpm_source], attrs[:key_signature],
                   attrs[:storage_tier] || "hot",
                   attrs[:storage_path], attrs.fetch(:available, 1), attrs[:in_use_by],
                   attrs[:parent_id], (attrs[:metadata] || {}).to_json,
                   attrs[:suno_id], (attrs[:alt_ids] || []).to_json,
                   (attrs[:lineage] || {}).to_json, attrs[:transient_map_path],
                   attrs[:match_confidence], attrs[:match_method]])
        id
      end

      def find(id)
        row = db.execute("SELECT * FROM entries WHERE id = ?", [id]).first
        row && deserialize(row)
      end

      def find_by_hash(hash)
        row = db.execute("SELECT * FROM entries WHERE file_hash = ?", [hash]).first
        row && deserialize(row)
      end

      def find_by_path(path)
        row = db.execute("SELECT * FROM entries WHERE file_path = ?", [path]).first
        row && deserialize(row)
      end

      def find_by_suno_id(suno_id)
        row = db.execute("SELECT * FROM entries WHERE suno_id = ?", [suno_id]).first
        row && deserialize(row)
      end

      def all(type: nil, available_only: false, limit: nil, offset: 0)
        sql = "SELECT * FROM entries"
        conditions = []
        params = []

        conditions << "type = ?" if type
        params << type if type
        conditions << "available = 1" if available_only
        sql << " WHERE " + conditions.join(" AND ") if conditions.any?
        sql << " ORDER BY created_at DESC"
        sql << " LIMIT #{limit.to_i}" if limit
        sql << " OFFSET #{offset.to_i}" if offset > 0

        db.execute(sql, params).map { |row| deserialize(row) }
      end

      def update(id, attrs)
        set_clauses = []
        params = []

        attrs.each do |key, value|
          next if key == :id
          if %i[metadata lineage alt_ids].include?(key)
            set_clauses << "#{key} = ?"
            params << value.to_json
          else
            set_clauses << "#{key} = ?"
            params << value
          end
        end

        return if set_clauses.empty?

        set_clauses << "updated_at = datetime('now')"
        params << id
        db.execute("UPDATE entries SET #{set_clauses.join(', ')} WHERE id = ?", params)
      end

      def delete(id)
        db.execute("DELETE FROM entries WHERE id = ?", [id])
        db.execute("DELETE FROM relationships WHERE parent_id = ? OR child_id = ?", [id, id])
      end

      def count(type: nil)
        if type
          db.execute("SELECT COUNT(*) AS cnt FROM entries WHERE type = ?", [type]).first["cnt"]
        else
          db.execute("SELECT COUNT(*) AS cnt FROM entries").first["cnt"]
        end
      end

      # ── Relationships ──────────────────────────────────

      def add_relationship(parent_id:, child_id:, relation:, position: 0)
        db.execute(<<~SQL, [parent_id, child_id, relation, position])
          INSERT OR REPLACE INTO relationships (parent_id, child_id, relation, position)
          VALUES (?, ?, ?, ?)
        SQL
      end

      def children(parent_id, relation: nil)
        sql = "SELECT e.* FROM entries e JOIN relationships r ON e.id = r.child_id WHERE r.parent_id = ?"
        params = [parent_id]
        if relation
          sql << " AND r.relation = ?"
          params << relation
        end
        sql << " ORDER BY r.position"
        db.execute(sql, params).map { |row| deserialize(row) }
      end

      def parents(child_id, relation: nil)
        sql = "SELECT e.* FROM entries e JOIN relationships r ON e.id = r.parent_id WHERE r.child_id = ?"
        params = [child_id]
        if relation
          sql << " AND r.relation = ?"
          params << relation
        end
        db.execute(sql, params).map { |row| deserialize(row) }
      end

      # ── Dedup / health ─────────────────────────────────

      def duplicates
        sql = <<~SQL
          SELECT e.* FROM entries e
          WHERE e.file_hash IS NOT NULL
          AND e.file_hash IN (
            SELECT file_hash FROM entries
            WHERE file_hash IS NOT NULL
            GROUP BY file_hash HAVING COUNT(*) > 1
          )
          ORDER BY e.file_hash, e.created_at
        SQL
        db.execute(sql).map { |row| deserialize(row) }
      end

      def missing_files
        db.execute("SELECT * FROM entries WHERE storage_path IS NOT NULL AND available = 1")
          .map { |row| deserialize(row) }
          .select do |entry|
            path = entry[:storage_path] || entry[:file_path]
            path && !File.exist?(path)
          end
      end

      def mark_unavailable(ids)
        return 0 if ids.empty?
        placeholders = ids.map { "?" }.join(",")
        db.execute("UPDATE entries SET available = 0, updated_at = datetime('now') WHERE id IN (#{placeholders})", ids)
        ids.size
      end

      def mark_available(ids)
        return 0 if ids.empty?
        placeholders = ids.map { "?" }.join(",")
        db.execute("UPDATE entries SET available = 1, updated_at = datetime('now') WHERE id IN (#{placeholders})", ids)
        ids.size
      end

      private

      def deserialize(row)
        return nil unless row
        row.transform_keys(&:to_sym).tap do |h|
          h[:available] = h[:available] == 1
          h[:metadata] = JSON.parse(h[:metadata] || "{}", symbolize_names: true)
          h[:alt_ids] = JSON.parse(h[:alt_ids] || "[]", symbolize_names: true)
          h[:lineage] = JSON.parse(h[:lineage] || "{}", symbolize_names: true)
        end
      end
    end
  end
end
