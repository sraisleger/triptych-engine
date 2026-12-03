#!/usr/bin/env ruby
# Backfill time_signature for already-analyzed entries by reading their transient maps.
# For entries without a transient map, infers from BPM heuristic alone.
#
# Usage: ruby backfill_time_sig.rb

require "json"
require "sqlite3"
require "fileutils"

MED_ROOT = File.expand_path("..", __dir__)
load File.join(MED_ROOT, "config", "database.rb")

rows = CatalogDB.db.execute(<<~SQL)
  SELECT id, suno_id, bpm, transient_map_path, time_signature
  FROM entries
  WHERE bpm_source = 'librosa'
  AND (time_signature IS NULL OR time_signature = '')
SQL

puts "Found #{rows.size} analyzed entries missing time_signature"

updated = 0
from_map = 0
from_heuristic = 0

rows.each do |row|
  ts = nil

  # Try reading from transient map first
  map_path = row["transient_map_path"]
  if map_path && File.exist?(map_path)
    begin
      map = JSON.parse(File.read(map_path))
      if map["time_signature"]
        ts = map["time_signature"]
        from_map += 1
      elsif map["beat_times"] && map["bpm"]
        # Infer from beat times + BPM using the same heuristic as Python
        bpm = map["bpm"].to_f
        beats = map["beat_times"]
        if beats.is_a?(Array) && beats.size >= 8
          intervals = beats.each_cons(2).map { |a, b| b - a }
          median = intervals.sort[intervals.size / 2]
          # Check 3-beat vs 4-beat grouping
          g3 = intervals.each_cons(3).map { |g| g.map { |v| (v - median).abs } .sum / 3.0 }
          g4 = intervals.each_cons(4).map { |g| g.map { |v| (v - median).abs } .sum / 4.0 }
          m3 = g3.sum / g3.size.to_f
          m4 = g4.sum / g4.size.to_f
          if bpm > 150 && m3 < m4 * 0.85
            ts = "6/8"
          elsif bpm <= 150 && m3 < m4 * 0.80
            ts = "3/4"
          elsif bpm > 160
            ts = "6/8"
          else
            ts = "4/4"
          end
          from_map += 1
        end
      end
    rescue JSON::ParserError
      # fall through to heuristic
    end
  end

  # Fallback: BPM-only heuristic
  unless ts
    bpm = row["bpm"].to_f
    ts = bpm > 160 ? "6/8" : "4/4"
    from_heuristic += 1
  end

  CatalogDB.db.execute(
    "UPDATE entries SET time_signature = ?, updated_at = datetime('now') WHERE id = ?",
    [ts, row["id"]]
  )
  updated += 1
  print "." if updated % 50 != 0
  puts "\n  #{updated} done (#{from_map} from map, #{from_heuristic} from heuristic)" if updated % 50 == 0
end

puts ""
puts "=== Backfill complete ==="
puts "  Updated: #{updated}"
puts "  From transient map: #{from_map}"
puts "  From BPM heuristic: #{from_heuristic}"

# Summary
stats = CatalogDB.db.execute(<<~SQL).each_with_object({}) { |r, h| h[r["time_signature"]] = r["count"] }
  SELECT time_signature, COUNT(*) as count FROM entries
  WHERE bpm_source = 'librosa' GROUP BY time_signature
SQL
puts "  Distribution: #{stats.inspect}"
