#!/usr/bin/env ruby
# Generate tracksheet JSON per song/project from catalog DB.
# Groups entries by parent song (via relationships) and outputs
# a structured JSON with all stems, covers, remixes, mashups.
#
# Usage:
#   ruby generate_tracksheets.rb                    # generate all
#   ruby generate_tracksheets.rb --song <suno_id>   # single song
#   ruby generate_tracksheets.rb --report           # just show summary

require "json"
require "fileutils"

MED_ROOT = File.expand_path("..", __dir__)
load File.join(MED_ROOT, "config", "database.rb")

OUTPUT_DIR = File.join(MED_ROOT, "catalog/tracksheets")
FileUtils.mkdir_p(OUTPUT_DIR)

report_only = ARGV.include?("--report")
single_song = nil
if ARGV.include?("--song")
  idx = ARGV.index("--song")
  single_song = ARGV[idx + 1] if idx && idx + 1 < ARGV.size
end

# Find all "parent" songs — entries that have children via relationships
# or entries of type "song" that have no parent
def find_parent_songs
  # Get all song-type entries
  songs = CatalogDB.all(limit: 3000).select { |e| e[:type] == "song" }

  # Also get entries that are parents in relationships
  parent_ids = CatalogDB.db.execute("SELECT DISTINCT parent_id FROM relationships")
                          .map { |r| r["parent_id"] }
  parents_from_rels = parent_ids.map { |id| CatalogDB.find(id) }.compact

  # Merge and dedupe by id
  all = (songs + parents_from_rels).uniq { |e| e[:id] }

  # Filter out duplicates (dedup_status = duplicate)
  all.reject { |e| e[:metadata]&.dig(:dedup_status) == "duplicate" }
end

def build_tracksheet(song)
  entry_id = song[:id]
  suno_id = song[:suno_id]

  # Get all children via relationships
  stems = CatalogDB.children(entry_id, relation: "stem_of")
                   .reject { |e| e[:metadata]&.dig(:dedup_status) == "duplicate" }
  covers = CatalogDB.children(entry_id, relation: "cover_of")
                    .reject { |e| e[:metadata]&.dig(:dedup_status) == "duplicate" }
  mashups = CatalogDB.children(entry_id, relation: "mashup_of")
                     .reject { |e| e[:metadata]&.dig(:dedup_status) == "duplicate" }
  remixes = CatalogDB.children(entry_id, relation: "remix_of")
                     .reject { |e| e[:metadata]&.dig(:dedup_status) == "duplicate" }

  # Load transient map if available
  tmap = nil
  if song[:transient_map_path] && File.exist?(song[:transient_map_path])
    tmap = JSON.parse(File.read(song[:transient_map_path]))
  end

  {
    id: entry_id,
    suno_id: suno_id,
    title: song[:title],
    artist: song[:artist],
    type: song[:type],
    bpm: song[:bpm],
    bpm_source: song[:bpm_source],
    duration: song[:duration_seconds],
    file_path: song[:file_path],
    available: song[:available],
    metadata: song[:metadata],
    transient_map: tmap ? {
      bpm: tmap["bpm"],
      beat_count: tmap["beat_count"],
      duration: tmap["duration"],
      first_beat: tmap["beat_times"]&.first,
      last_beat: tmap["beat_times"]&.last,
    } : nil,
    stems: stems.map { |s| entry_to_summary(s) },
    covers: covers.map { |c| entry_to_summary(c) },
    mashups: mashups.map { |m| entry_to_summary(m) },
    remixes: remixes.map { |r| entry_to_summary(r) },
    stats: {
      stem_count: stems.size,
      cover_count: covers.size,
      mashup_count: mashups.size,
      remix_count: remixes.size,
      total_children: stems.size + covers.size + mashups.size + remixes.size,
    },
  }
end

def entry_to_summary(e)
  tmap_bpm = nil
  if e[:transient_map_path] && File.exist?(e[:transient_map_path])
    begin
      t = JSON.parse(File.read(e[:transient_map_path]))
      tmap_bpm = t["bpm"]
    rescue
    end
  end

  {
    id: e[:id],
    suno_id: e[:suno_id],
    title: e[:title],
    type: e[:type],
    bpm: e[:bpm] || tmap_bpm,
    bpm_source: e[:bpm_source],
    duration: e[:duration_seconds],
    file_path: e[:file_path],
    file_hash: e[:file_hash],
    available: e[:available],
    match_method: e[:match_method],
    match_confidence: e[:match_confidence],
    dedup_status: e[:metadata]&.dig(:dedup_status),
    lineage: e[:lineage],
  }
end

# Main
songs = find_parent_songs
puts "Found #{songs.size} parent songs"

if single_song
  songs = songs.select { |s| s[:suno_id] == single_song || s[:id] == single_song }
  puts "Filtered to single song: #{songs.first&.dig(:title)}"
end

if report_only
  puts ""
  puts "=== Tracksheet Report ==="
  songs.sort_by { |s| -(s[:metadata]&.dig(:dedup_status) == "canonical" ? 0 : 1) }.each do |song|
    children = CatalogDB.children(song[:id])
    stem_count = children.count { |c| c[:type] == "stem" }
    cover_count = children.count { |c| c[:type] == "cover" }
    mashup_count = children.count { |c| c[:type] == "mashup" }
    remix_count = children.count { |c| c[:type] == "remix" }
    total = stem_count + cover_count + mashup_count + remix_count
    next if total == 0
    puts "  #{song[:title]&.slice(0,40)}  bpm=#{song[:bpm]&.round(1) || "?"}  stems=#{stem_count} covers=#{cover_count} mashups=#{mashup_count} remixes=#{remix_count} total=#{total}"
  end
  exit
end

puts "Generating tracksheets to #{OUTPUT_DIR}..."
puts ""

generated = 0
start_time = Time.now

songs.each do |song|
  tracksheet = build_tracksheet(song)
  next if tracksheet[:stats][:total_children] == 0 && tracksheet[:type] != "song"

  # Filename: {suno_id_prefix}-{slug}.json
  prefix = song[:suno_id]&.slice(0, 8) || song[:id].slice(0, 8)
  slug = (song[:title] || "untitled").downcase.gsub(/[^a-z0-9]+/, "-").gsub(/^-+|-+$/, "").slice(0, 50)
  filename = "#{prefix}-#{slug}.json"
  filepath = File.join(OUTPUT_DIR, filename)

  File.write(filepath, JSON.pretty_generate(tracksheet))
  generated += 1
end

elapsed = Time.now - start_time
puts "Generated #{generated} tracksheets in #{elapsed.round(1)}s"
puts "Output: #{OUTPUT_DIR}"

# Summary
all_songs = songs.select { |s| s[:type] == "song" }
songs_with_stems = songs.count { |s| CatalogDB.children(s[:id], relation: "stem_of").any? }
songs_with_covers = songs.count { |s| CatalogDB.children(s[:id], relation: "cover_of").any? }
songs_with_mashups = songs.count { |s| CatalogDB.children(s[:id], relation: "mashup_of").any? }

puts ""
puts "=== Summary ==="
puts "Total songs: #{all_songs.size}"
puts "Songs with stems: #{songs_with_stems}"
puts "Songs with covers: #{songs_with_covers}"
puts "Songs with mashups: #{songs_with_mashups}"
puts "Total tracksheets: #{generated}"
