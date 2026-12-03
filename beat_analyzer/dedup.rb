#!/usr/bin/env ruby
# Compute file hashes for all entries with file_path, mark duplicates.
# Idempotent: skips entries that already have a file_hash.
#
# Usage:
#   ruby dedup.rb                 # hash all unhashed entries
#   ruby dedup.rb --limit 50      # stop after 50
#   ruby dedup.rb --report        # just show dedup report, no hashing

require "digest"
require "json"
require "fileutils"

MED_ROOT = File.expand_path("..", __dir__)
load File.join(MED_ROOT, "config", "database.rb")

report_only = ARGV.include?("--report")
limit = nil
if ARGV.include?("--limit")
  idx = ARGV.index("--limit")
  limit = ARGV[idx + 1].to_i if idx && idx + 1 < ARGV.size
end

if report_only
  # Just show the dedup report
  dups = CatalogDB.db.execute(<<~SQL)
    SELECT suno_id, COUNT(*) as cnt, GROUP_CONCAT(id, "|") as ids,
           GROUP_CONCAT(file_path, "|") as paths,
           GROUP_CONCAT(file_size, "|") as sizes
    FROM entries
    WHERE suno_id IS NOT NULL AND file_path IS NOT NULL
    GROUP BY suno_id
    HAVING cnt > 1
    ORDER BY cnt DESC
  SQL

  puts "=== Dedup Report ==="
  puts "Duplicate suno_ids with multiple file_paths: #{dups.size}"
  puts "Total duplicate entries: #{dups.sum { |d| d["cnt"].to_i - 1 }}"
  puts ""

  # Size breakdown
  total_waste = 0
  dups.each do |d|
    sizes = d["sizes"].to_s.split("|").map(&:to_i)
    # Keep largest, waste the rest
    largest = sizes.max || 0
    waste = sizes.sum - largest
    total_waste += waste
  end
  puts "Estimated wasted space from duplicates: #{(total_waste / 1024.0 / 1024.0).round(1)} MB"

  # By type
  by_type = {}
  dups.each do |d|
    entries = d["ids"].to_s.split("|").map { |id| CatalogDB.find(id) }.compact
    entries.each do |e|
      by_type[e[:type]] = (by_type[e[:type]] || 0) + 1
    end
  end
  puts "Duplicate entries by type: #{by_type.inspect}"
  exit
end

# Hash entries without file_hash
entries = CatalogDB.all(limit: 3000).select { |e| e[:file_path] && e[:file_hash].nil? }
entries = entries.first(limit) if limit

puts "Found #{entries.size} entries to hash"
puts ""

hashed = 0
errors = 0
start_time = Time.now

entries.each_with_index do |entry, i|
  file_path = entry[:file_path]
  unless file_path && File.exist?(file_path)
    errors += 1
    next
  end

  print "[#{i+1}/#{entries.size}] Hashing #{entry[:title]&.slice(0,40)}... "
  $stdout.flush

  begin
    hash = Digest::SHA256.file(file_path).hexdigest
    CatalogDB.update(entry[:id], { file_hash: hash, file_size: File.size(file_path) })
    hashed += 1
    puts "OK (#{hash[0,12]}...)"
  rescue StandardError => e
    errors += 1
    puts "ERROR: #{e.message}"
  end

  break if limit && hashed >= limit
end

elapsed = Time.now - start_time
puts ""
puts "=== Done in #{elapsed.round(0)}s ==="
puts "  Hashed: #{hashed}"
puts "  Errors: #{errors}"

# Now report duplicates by file_hash
hash_dups = CatalogDB.db.execute(<<~SQL)
  SELECT file_hash, COUNT(*) as cnt, GROUP_CONCAT(id, "|") as ids
  FROM entries
  WHERE file_hash IS NOT NULL
  GROUP BY file_hash
  HAVING cnt > 1
  ORDER BY cnt DESC
SQL

puts "  Duplicate file_hashes: #{hash_dups.size}"
if hash_dups.any?
  puts ""
  puts "True duplicates (identical files):"
  hash_dups.first(10).each do |d|
    ids = d["ids"].to_s.split("|")
    entries_info = ids.map { |id| CatalogDB.find(id) }.compact.map do |e|
      "#{e[:type]} #{e[:title]&.slice(0,30)} #{File.basename(e[:file_path].to_s)[0,40]}"
    end
    puts "  #{d["file_hash"][0,12]}... (#{d["cnt"]} copies):"
    entries_info.each { |info| puts "    #{info}" }
  end
end

# Also report suno_id duplicates
suno_dups = CatalogDB.db.execute(<<~SQL)
  SELECT suno_id, COUNT(*) as cnt
  FROM entries
  WHERE suno_id IS NOT NULL AND file_path IS NOT NULL
  GROUP BY suno_id
  HAVING cnt > 1
SQL
puts ""
puts "  Duplicate suno_ids (same clip, multiple copies): #{suno_dups.size}"
puts "  Total duplicate entries to dedup: #{suno_dups.sum { |d| d["cnt"].to_i - 1 }}"
