#!/usr/bin/env ruby
# Full pipeline: import → scan → analyze → update DB
# Runs everything in one process to avoid DB connection issues.
#
# Usage: ruby full_pipeline.rb [--limit N] [--verbose] [--skip-import]

require "json"
require "securerandom"
require "fileutils"
require "sqlite3"
require "time"
require "open3"

MED_ROOT = File.expand_path("..", __dir__)
load File.join(MED_ROOT, "config", "database.rb")
load File.join(MED_ROOT, "config", "suno_importer.rb")

skip_import = ARGV.include?("--skip-import")
verbose = ARGV.include?("--verbose") || ARGV.include?("-v")
limit = nil
if ARGV.include?("--limit")
  idx = ARGV.index("--limit")
  limit = ARGV[idx + 1].to_i if idx && idx + 1 < ARGV.size
end

# ── Phase 1: Import ────────────────────────────────────
if skip_import
  puts "Skipping import (using existing DB)"
else
  puts "=== Phase 1: Import Suno clips ==="
  CatalogDB.reset!
  json_path = File.join(MED_ROOT, "catalog/suno-explorer-full-backup-2026-08-27.json")
  result = SunoImporter.import_library(json_path)
  puts "  Inserted: #{result[:inserted]}, Errors: #{result[:errors].size}"
end

# ── Phase 2: Scan and match ────────────────────────────
puts ""
puts "=== Phase 2: Scan and match media files ==="
media_dir = File.join(MED_ROOT, "catalog/media")
scan = SunoImporter.scan_and_match(media_dir)
puts "  Scanned: #{scan[:scanned]}, Matched: #{scan[:matched]}, Unmatched: #{scan[:unmatched]}"

# ── Export for Python analysis ─────────────────────────
rows = CatalogDB.db.execute(
  "SELECT id, suno_id, file_path FROM entries WHERE file_path IS NOT NULL AND (bpm_source IS NULL OR bpm_source != 'librosa')"
)
entries = rows.map do |r|
  { id: r["id"], suno_id: r["suno_id"], file_path: r["file_path"] }
end

if limit
  entries = entries.first(limit)
end

input_json = "/tmp/batch_input.json"
output_json = "/tmp/batch_output.json"
File.write(input_json, JSON.generate(entries))
puts "  Exported #{entries.size} entries for analysis"

# ── Phase 3: Python audio analysis ─────────────────────
puts ""
puts "=== Phase 3: Audio analysis (librosa BPM + transient maps) ==="
puts "  Processing #{entries.size} files..."

venv_python = File.join(MED_ROOT, "beat_analyzer/venv/bin/python")
script = File.join(MED_ROOT, "beat_analyzer/batch_analyze.py")

cmd = [venv_python, script, input_json, output_json]
cmd << "--verbose" if verbose

stdout, stderr, status = Open3.capture3(*cmd)
print stdout
print stderr if stderr && !stderr.empty?
puts "  Exit status: #{status.exitstatus}" unless status.success?

# ── Import results back into DB ─────────────────────────
puts ""
puts "=== Importing analysis results into DB ==="
if File.exist?(output_json)
  results = JSON.parse(File.read(output_json))
  updated = 0
  errors = 0

  results.each do |r|
    if r["error"]
      errors += 1
      next
    end
    CatalogDB.db.execute(
      "UPDATE entries SET bpm = ?, bpm_source = 'librosa', transient_map_path = ?, updated_at = datetime('now') WHERE id = ?",
      [r["bpm"], r["transient_map_path"], r["id"]]
    )
    updated += 1
  end

  puts "  Updated: #{updated}, Errors: #{errors}"
else
  puts "  ERROR: Output file not found"
end

# ── Summary ────────────────────────────────────────────
puts ""
puts "=== Summary ==="
total = CatalogDB.count
linked = CatalogDB.db.execute("SELECT COUNT(*) as cnt FROM entries WHERE file_path IS NOT NULL").first["cnt"]
analyzed = CatalogDB.db.execute("SELECT COUNT(*) as cnt FROM entries WHERE bpm_source = 'librosa'").first["cnt"]
puts "  Total entries: #{total}"
puts "  With file_path: #{linked}"
puts "  Analyzed (librosa BPM): #{analyzed}"

if analyzed > 0
  bpm_stats = CatalogDB.db.execute(
    "SELECT MIN(bpm) as min_bpm, MAX(bpm) as max_bpm, AVG(bpm) as avg_bpm FROM entries WHERE bpm_source = 'librosa'"
  ).first
  puts "  BPM range: #{bpm_stats["min_bpm"].round(1)} - #{bpm_stats["max_bpm"].round(1)} (avg #{bpm_stats["avg_bpm"].round(1)})"

  # BPM discrepancy check
  discrepancies = 0
  checked = 0
  all_rows = CatalogDB.db.execute("SELECT bpm, metadata FROM entries WHERE bpm_source = 'librosa'")
  all_rows.each do |row|
    begin
      meta = JSON.parse(row["metadata"])
      claimed = meta["suno_claimed_bpm"]
      if claimed
        diff = (row["bpm"] - claimed.to_f).abs
        discrepancies += 1 if diff > 5.0
        checked += 1
      end
    rescue
    end
  end
  if checked > 0
    puts "  BPM discrepancy (>5 BPM vs Suno claimed): #{discrepancies}/#{checked} checked"
  end
end

# Types breakdown
types = {}
CatalogDB.all(limit: 3000).each do |e|
  types[e[:type]] = (types[e[:type]] || 0) + 1
end
puts "  Types: #{types.inspect}"

rels = CatalogDB.db.execute("SELECT relation, COUNT(*) as cnt FROM relationships GROUP BY relation")
puts "  Relationships: #{rels.inspect}"

puts ""
puts "Done."
