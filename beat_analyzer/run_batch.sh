#!/bin/bash
# Orchestrates batch audio analysis:
# 1. Ruby exports matched entries from catalog.db → input JSON
# 2. Python (venv) analyzes audio files → output JSON
# 3. Ruby imports results back into catalog.db
#
# Usage: ./run_batch.sh [--limit N] [--verbose]

set -e
cd "$(dirname "$0")/.."

BEAT_DIR="beat_analyzer"
INPUT_JSON="/tmp/batch_input.json"
OUTPUT_JSON="/tmp/batch_output.json"
LIMIT=""
VERBOSE=""

# Parse args
while [[ $# -gt 0 ]]; do
  case $1 in
    --limit) LIMIT="--limit $2"; shift 2 ;;
    --verbose|-v) VERBOSE="-v"; shift ;;
    *) shift ;;
  esac
done

echo "=== Step 1: Export matched entries from DB ==="
ruby -e '
require "json"
require "sqlite3"

db = SQLite3::Database.new("config/catalog.db")
db.results_as_hash = true

rows = db.execute("SELECT id, suno_id, file_path FROM entries WHERE file_path IS NOT NULL AND (bpm_source IS NULL OR bpm_source != \"librosa\")")
entries = rows.map do |r|
  { id: r["id"], suno_id: r["suno_id"], file_path: r["file_path"] }
end
File.write("/tmp/batch_input.json", JSON.generate(entries))
puts "Exported #{entries.size} entries"
'

echo ""
echo "=== Step 2: Run Python audio analysis ==="
source "$BEAT_DIR/venv/bin/activate"
python "$BEAT_DIR/batch_analyze.py" "$INPUT_JSON" "$OUTPUT_JSON" $LIMIT $VERBOSE

echo ""
echo "=== Step 3: Import results back into DB ==="
ruby -e '
require "json"
require "sqlite3"

results = JSON.parse(File.read("/tmp/batch_output.json"))
db = SQLite3::Database.new("config/catalog.db")

updated = 0
errors = 0
results.each do |r|
  if r["error"]
    errors += 1
    next
  end
  db.execute(
    "UPDATE entries SET bpm = ?, bpm_source = \"librosa\", transient_map_path = ?, updated_at = datetime(\"now\") WHERE id = ?",
    [r["bpm"], r["transient_map_path"], r["id"]]
  )
  updated += 1
end

puts "Updated: #{updated}"
puts "Errors: #{errors}"

# Summary stats
bpm_stats = db.execute("SELECT MIN(bpm) as min_bpm, MAX(bpm) as max_bpm, AVG(bpm) as avg_bpm, COUNT(*) as cnt FROM entries WHERE bpm_source = \"librosa\"").first
if bpm_stats[3] > 0
  puts "BPM range: #{bpm_stats[0].round(1)} - #{bpm_stats[1].round(1)} (avg #{bpm_stats[2].round(1)})"
end

# BPM discrepancy check
discrepancies = 0
checked = 0
all_rows = db.execute("SELECT bpm, metadata FROM entries WHERE bpm_source = \"librosa\"")
all_rows.each do |row|
  begin
    meta = JSON.parse(row[1])
    claimed = meta["suno_claimed_bpm"]
    if claimed
      diff = (row[0] - claimed.to_f).abs
      discrepancies += 1 if diff > 5.0
      checked += 1
    end
  rescue
  end
end
if checked > 0
  puts "BPM discrepancy (>5 BPM vs Suno claimed): #{discrepancies}/#{checked} checked"
end
'

echo ""
echo "=== Done ==="
