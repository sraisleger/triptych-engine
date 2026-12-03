#!/usr/bin/env ruby
# Resumable download loop for Suno clips that have audio_url but no local file.
# Downloads one file at a time, saves to media dir, updates DB.
# If killed/crashed, just restart — it skips anything already downloaded.
#
# Usage:
#   ruby download_loop.rb                 # download all missing
#   ruby download_loop.rb --limit 50      # stop after 50 downloads
#   ruby download_loop.rb --sleep 2       # sleep 2s between downloads
#   ruby download_loop.rb --dry-run       # show what would be downloaded without downloading

require "json"
require "net/http"
require "uri"
require "fileutils"
require "time"

MED_ROOT = File.expand_path("..", __dir__)
load File.join(MED_ROOT, "config", "database.rb")
load File.join(MED_ROOT, "config", "suno_importer.rb")

# Parse args
limit = nil
sleep_sec = 0
dry_run = ARGV.include?("--dry-run")
if ARGV.include?("--limit")
  idx = ARGV.index("--limit")
  limit = ARGV[idx + 1].to_i if idx && idx + 1 < ARGV.size
end
if ARGV.include?("--sleep")
  idx = ARGV.index("--sleep")
  sleep_sec = ARGV[idx + 1].to_f if idx && idx + 1 < ARGV.size
end

DOWNLOAD_DIR = File.join(MED_ROOT, "catalog/media/DOWNLOADED")
FileUtils.mkdir_p(DOWNLOAD_DIR)

# Query entries with audio_url but no file_path
entries = CatalogDB.all(limit: 3000).select do |e|
  e[:file_path].nil? && e[:metadata]&.dig(:audio_url)
end

total = entries.size
puts "Found #{total} clips to download"
puts "Download dir: #{DOWNLOAD_DIR}"
puts "Dry run: #{dry_run}" if dry_run
puts "Sleep between downloads: #{sleep_sec}s" if sleep_sec > 0
puts ""

downloaded = 0
skipped = 0
errors = 0
start_time = Time.now

entries.each_with_index do |entry, i|
  entry_id = entry[:id]
  suno_id = entry[:suno_id]
  url = entry[:metadata][:audio_url]
  title = entry[:title] || ""
  type = entry[:type] || ""

  # Build filename: {suno_id_prefix}-{slugified_title}.mp3
  prefix = suno_id&.slice(0, 8) || entry_id.slice(0, 8)
  slug = title.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/^-+|-+$/, "").slice(0, 50) || "untitled"
  filename = "#{prefix}-#{slug}.mp3"
  filepath = File.join(DOWNLOAD_DIR, filename)

  # Skip if already downloaded (idempotent)
  if File.exist?(filepath) && File.size(filepath) > 0
    # Link it to the DB entry
    SunoImporter.send(:link_file_to_entry, entry, filepath, method: "downloaded", confidence: "certain")
    skipped += 1
    next
  end

  if dry_run
    puts "[#{i+1}/#{total}] WOULD DOWNLOAD #{type.ljust(6)} #{title[0,40]}  -> #{filename}"
    downloaded += 1
    next
  end

  print "[#{i+1}/#{total}] Downloading #{type.ljust(6)} #{title[0,40]}... "
  $stdout.flush

  begin
    uri = URI.parse(url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.read_timeout = 60
    http.open_timeout = 15

    request = Net::HTTP::Get.new(uri.request_uri)
    response = http.request(request)

    if response.code == "200"
      File.write(filepath, response.body, mode: "wb")
      file_size = File.size(filepath)

      # Link file to DB entry
      SunoImporter.send(:link_file_to_entry, entry, filepath, method: "downloaded", confidence: "certain")
      downloaded += 1

      elapsed = Time.now - start_time
      rate = downloaded / elapsed if elapsed > 0
      puts "OK (#{file_size} bytes, #{rate&.round(1)}/s)" if downloaded % 10 == 0 || downloaded <= 5
      print "." if downloaded % 10 != 0
    else
      errors += 1
      puts "FAIL (HTTP #{response.code})"
    end
  rescue StandardError => e
    errors += 1
    puts "ERROR: #{e.message}"
    # Clean up partial file
    File.delete(filepath) if File.exist?(filepath) && File.size(filepath) == 0
  end

  $stdout.flush

  break if limit && downloaded >= limit

  sleep sleep_sec if sleep_sec > 0
end

puts ""
elapsed = Time.now - start_time
puts "=== Done in #{elapsed.round(0)}s ==="
puts "  Downloaded: #{downloaded}"
puts "  Skipped:    #{skipped}"
puts "  Errors:     #{errors}"

# Summary
linked = CatalogDB.db.execute("SELECT COUNT(*) as cnt FROM entries WHERE file_path IS NOT NULL").first["cnt"]
total_entries = CatalogDB.count
puts "  DB: #{total_entries} entries, #{linked} with file_path, #{total_entries - linked} without"
