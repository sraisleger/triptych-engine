#!/usr/bin/env ruby
# Resumable BPM/transient analysis loop for the Triptych catalog
# (media/catalog.db). Ported from vendor/MED/beat_analyzer/analyze_loop.rb —
# same semantics: one file at a time, DB updated after each; restart skips
# anything already analyzed.
#
#   ruby scripts/analyze_catalog.rb                 # all unanalyzed
#   ruby scripts/analyze_catalog.rb --limit 5       # stop after N files
#   ruby scripts/analyze_catalog.rb --priority      # songs first (default on)
#   ruby scripts/analyze_catalog.rb --sleep 1       # throttle CPU
#   ruby scripts/analyze_catalog.rb --db PATH --python BIN
#
# Writes bpm, bpm_source='librosa', time_signature, transient_map_path —
# the fields TracksetResolver + the segmenter read. Transient maps land in
# media/analysis/transient_maps/.

require "json"
require "fileutils"
require "sqlite3"
require "open3"

ENGINE_ROOT = File.expand_path("..", __dir__)
$LOAD_PATH.unshift(File.join(ENGINE_ROOT, "lib"))
require "triptych/config"
require_relative "../app/services/triptych/ingest/catalog_db"

def self.description
  <<~DESC
    Purpose: run librosa BPM/transient analysis over unanalyzed catalog entries so TracksetResolver has bpm_source='librosa' data (P2 gate).
    Usage: ruby scripts/analyze_catalog.rb [--limit N] [--priority] [--sleep S] [--db PATH] [--python BIN]
    Safety: reads audio files referenced by catalog.db; updates only
      bpm/time_signature/transient_map_path on its rows; writes transient
      JSON under media/analysis/. Resumable — re-run skips completed rows.
  DESC
end

# ── args ──────────────────────────────────────────────────────────────
limit = nil
priority = !ARGV.include?("--no-priority") # songs-first by default
sleep_sec = 0
db_path = Triptych.config.med_db_path
python = ENV.fetch("PYTHON", "python3")
i = 0
while i < ARGV.size
  case ARGV[i]
  when "--limit"  then i += 1; limit = ARGV[i].to_i
  when "--sleep"  then i += 1; sleep_sec = ARGV[i].to_f
  when "--db"     then i += 1; db_path = ARGV[i]
  when "--python" then i += 1; python = ARGV[i]
  when "-h", "--help" then puts description; exit 0
  end
  i += 1
end

ANALYZE_SCRIPT = File.join(Triptych.config.python_scripts_dir, "analyze_one.py")
TRANSIENT_MAPS_DIR = File.join(Triptych.config.media_root, "analysis", "transient_maps")
FileUtils.mkdir_p(TRANSIENT_MAPS_DIR)

db = Triptych::Ingest::CatalogDb.new(db_path: db_path)

order_clause = priority ? <<~SQL : "ORDER BY created_at"
  ORDER BY CASE type WHEN 'song' THEN 1 WHEN 'cover' THEN 2 WHEN 'remix' THEN 3
           WHEN 'mashup' THEN 4 WHEN 'stem' THEN 5 ELSE 6 END, title
SQL

# For stems, only Vocals/Backing_Vocals/Drums carry the signals section
# detection needs; other stem roles inherit from their parent.
rows = db.db.execute(<<~SQL)
  SELECT id, suno_id, file_path, title, type FROM entries
  WHERE file_path IS NOT NULL
  AND available = 1
  AND (bpm_source IS NULL OR bpm_source != 'librosa'
       OR transient_map_path IS NULL OR transient_map_path = '')
  AND (
    type != 'stem'
    OR json_extract(lineage, '$.stem_type_group_name') IN ('Vocals', 'Backing_Vocals', 'Drums')
  )
  #{order_clause}
SQL

rows = rows.first(limit) if limit
total = rows.size
puts "Found #{total} files to analyze (#{File.exist?(ANALYZE_SCRIPT) ? 'script ok' : 'MISSING ' + ANALYZE_SCRIPT})"
puts "Priority: #{priority ? 'songs first' : 'chronological'}  python: #{python}  sleep: #{sleep_sec}s"
puts

analyzed = errors = skipped = 0
start_time = Time.now

rows.each_with_index do |row, i|
  entry_id  = row["id"]
  file_path = row["file_path"]
  title     = (row["title"] || "")[0, 45]
  type      = row["type"] || ""

  unless file_path && File.exist?(file_path)
    puts "[#{i + 1}/#{total}] SKIP (missing file): #{type} #{title}"
    skipped += 1
    next
  end

  # transient map filename: suno_id when present, else entry id
  key = row["suno_id"] || "entry-#{entry_id}"
  map_path = File.join(TRANSIENT_MAPS_DIR, "#{key}.json")

  stdout, stderr, status = Open3.capture3(python, ANALYZE_SCRIPT, file_path, map_path)

  if status.success? && (result = (JSON.parse(stdout) rescue nil)) && result["bpm"]
    ts = result["time_signature"] || "4/4"
    db.db.execute(
      "UPDATE entries SET bpm = ?, bpm_source = 'librosa', transient_map_path = ?, time_signature = ?, updated_at = datetime('now') WHERE id = ?",
      [result["bpm"], map_path, ts, entry_id]
    )
    analyzed += 1
    elapsed = Time.now - start_time
    rate = analyzed / elapsed if elapsed.positive?
    eta = (total - analyzed - skipped - errors) / rate if rate&.positive?
    puts "[#{i + 1}/#{total}] OK  #{type.ljust(5)} bpm=#{result['bpm'].round(1).to_s.ljust(6)} #{ts.ljust(4)} #{title}  (done=#{analyzed} #{rate&.round(2)}/s ETA #{eta&.round(0)}s)"
  else
    errors += 1
    msg = (JSON.parse(stdout) rescue nil)&.dig("error") || stderr.to_s.lines.last&.strip || "unknown"
    puts "[#{i + 1}/#{total}] ERR #{type.ljust(5)} #{title} — #{msg[0, 120]}"
  end

  sleep(sleep_sec) if sleep_sec.positive? && i < total - 1
end

db.close
puts
puts "Done: analyzed=#{analyzed} errors=#{errors} skipped=#{skipped} in #{(Time.now - start_time).round(0)}s"
