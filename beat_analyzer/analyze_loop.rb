#!/usr/bin/env ruby
# Resumable single-record audio analysis loop.
# Processes one file at a time, updates DB immediately after each.
# If killed/crashed, just restart — it skips anything already done.
#
# Usage:
#   ruby analyze_loop.rb                 # process all unanalyzed
#   ruby analyze_loop.rb --limit 50      # stop after 50 files
#   ruby analyze_loop.rb --priority      # do songs first, then stems, etc.
#   ruby analyze_loop.rb --sleep 1       # sleep 1s between files (reduce CPU load)
#
# To stop: Ctrl+C or kill the process. Restart anytime.

require "json"
require "securerandom"
require "fileutils"
require "sqlite3"
require "time"
require "open3"

MED_ROOT = File.expand_path("..", __dir__)
load File.join(MED_ROOT, "config", "database.rb")
load File.join(MED_ROOT, "config", "suno_importer.rb")

# Parse args
limit = nil
priority = ARGV.include?("--priority")
sleep_sec = 0
if ARGV.include?("--limit")
  idx = ARGV.index("--limit")
  limit = ARGV[idx + 1].to_i if idx && idx + 1 < ARGV.size
end
if ARGV.include?("--sleep")
  idx = ARGV.index("--sleep")
  sleep_sec = ARGV[idx + 1].to_f if idx && idx + 1 < ARGV.size
end

VENV_PYTHON = File.join(MED_ROOT, "beat_analyzer", "venv/bin/python")
ANALYZE_SCRIPT = File.join(MED_ROOT, "beat_analyzer", "analyze_one.py")
TRANSIENT_MAPS_DIR = File.join(MED_ROOT, "catalog/transient_maps")
FileUtils.mkdir_p(TRANSIENT_MAPS_DIR)

# Build query — skip entries already analyzed
# Priority order: song > cover > remix > mashup > stem (songs are most useful for reference)
# For stems, only analyze Vocals, Backing_Vocals, and Drums — these are the signals
# needed for section detection (vocal entry/exit + drum downbeat confirmation).
# Other stem types (Bass, Synth, Strings, etc.) inherit section markers from their parent.
order_clause = priority ? "ORDER BY CASE type WHEN 'song' THEN 1 WHEN 'cover' THEN 2 WHEN 'remix' THEN 3 WHEN 'mashup' THEN 4 WHEN 'stem' THEN 5 ELSE 6 END, title" : "ORDER BY created_at"

query = <<~SQL
  SELECT id, suno_id, file_path, title, type FROM entries
  WHERE file_path IS NOT NULL
  AND (bpm_source IS NULL OR bpm_source != 'librosa' OR transient_map_path IS NULL OR transient_map_path = '')
  AND (
    type != 'stem'
    OR json_extract(lineage, '$.stem_type_group_name') IN ('Vocals', 'Backing_Vocals', 'Drums')
  )
  #{order_clause}
SQL

rows = CatalogDB.db.execute(query)
total = rows.size
puts "Found #{total} files to analyze"
puts "Priority mode: #{priority ? 'songs first' : 'chronological'}"
puts "Sleep between files: #{sleep_sec}s" if sleep_sec > 0
puts ""

analyzed = 0
errors = 0
skipped = 0
start_time = Time.now

rows.each_with_index do |row, i|
  entry_id = row["id"]
  suno_id = row["suno_id"]
  file_path = row["file_path"]
  title = row["title"] || ""
  type = row["type"] || ""

  # Check file exists
  unless file_path && File.exist?(file_path)
    puts "[#{i+1}/#{total}] SKIP (missing): #{type} #{title[0,40]}"
    skipped += 1
    next
  end

  # Check if already done (idempotent — maybe another process did it)
  existing = CatalogDB.db.execute(
    "SELECT bpm_source, transient_map_path FROM entries WHERE id = ?", [entry_id]
  ).first
  if existing["bpm_source"] == "librosa" && existing["transient_map_path"] && File.exist?(existing["transient_map_path"])
    skipped += 1
    next
  end

  # Run Python analysis for this one file
  map_path = File.join(TRANSIENT_MAPS_DIR, "#{suno_id}.json")
  stdout, stderr, status = Open3.capture3(VENV_PYTHON, ANALYZE_SCRIPT, file_path, map_path)

  if status.success?
    result = JSON.parse(stdout) rescue nil
    if result && result["bpm"]
      ts = result["time_signature"] || "4/4"
      CatalogDB.db.execute(
        "UPDATE entries SET bpm = ?, bpm_source = 'librosa', transient_map_path = ?, time_signature = ?, updated_at = datetime('now') WHERE id = ?",
        [result["bpm"], map_path, ts, entry_id]
      )
      analyzed += 1
      elapsed = Time.now - start_time
      rate = analyzed / elapsed if elapsed > 0
      eta = (total - analyzed - skipped) / rate if rate && rate > 0
      puts "[#{i+1}/#{total}] OK  #{type.ljust(6)} bpm=#{result["bpm"].round(1).to_s.ljust(6)} #{ts.ljust(4)} #{title[0,45]}  (#{analyzed} done, #{rate&.round(1)}/s, ETA #{eta&.round(0)}s)" if analyzed % 5 == 0 || analyzed <= 10
      print "." if analyzed % 5 != 0
    else
      errors += 1
      err_msg = result&.dig("error") || "unknown"
      puts ""
      puts "[#{i+1}/#{total}] ERR #{type.ljust(6)} #{title[0,50]} — #{err_msg}"
    end
  else
    errors += 1
    puts ""
    puts "[#{i+1}/#{total}] ERR #{type.ljust(6)} #{title[0,50]} — exit #{status.exitstatus}"
    puts "  stderr: #{stderr[0,200]}" if stderr && !stderr.empty?
  end

  $stdout.flush

  break if limit && analyzed >= limit

  sleep sleep_sec if sleep_sec > 0
end

puts ""
elapsed = Time.now - start_time
puts "=== Done in #{elapsed.round(0)}s ==="
puts "  Analyzed: #{analyzed}"
puts "  Skipped:  #{skipped}"
puts "  Errors:   #{errors}"

# Summary
total_db = CatalogDB.count
linked = CatalogDB.db.execute("SELECT COUNT(*) as cnt FROM entries WHERE file_path IS NOT NULL").first["cnt"]
done = CatalogDB.db.execute("SELECT COUNT(*) as cnt FROM entries WHERE bpm_source = 'librosa'").first["cnt"]
puts "  DB total: #{total_db}, linked: #{linked}, analyzed: #{done}"
puts "  Remaining: #{linked - done}"

if done > 0
  bpm_stats = CatalogDB.db.execute(
    "SELECT MIN(bpm) as min_bpm, MAX(bpm) as max_bpm, AVG(bpm) as avg_bpm FROM entries WHERE bpm_source = 'librosa'"
  ).first
  puts "  BPM range: #{bpm_stats["min_bpm"]&.round(1)} - #{bpm_stats["max_bpm"]&.round(1)} (avg #{bpm_stats["avg_bpm"]&.round(1)})"
end
