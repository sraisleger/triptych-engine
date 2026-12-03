#!/usr/bin/env ruby
# frozen_string_literal: true

require "sqlite3"

# Re-link Triptych take master_path values to files that actually exist.
#
# Background:
#   triptych_takes.master_path was synced from MED's file_path before MED
#   moved and offloaded its catalog to the cold tier, so every stored path
#   is dead while the external drive is unplugged. When the drive is
#   mounted again, run this script to repair each take's master_path using
#   the first candidate that exists on disk:
#     1. the currently stored master_path (already fine → untouched)
#     2. MED catalog file_path
#     3. MED catalog storage_path (the cold-tier location, e.g.
#        /media/scott/arcane/HQ/MEDIA/...)
#
#   After relinking, opening any session/stage page re-renders stale takes
#   through the v2 single-pass pipeline automatically (Segmenter#stale?
#   detects the old-pipeline digests). See
#   docs/TRIPTYCH_PLAYBACK_WALKTHROUGH_2026-10-08.md.
#
# Usage:
#   ruby scripts/relink_master_paths.rb            # dry run (default)
#   ruby scripts/relink_master_paths.rb --apply    # write updates
#
# Safety:
#   Dry-run by default. With --apply, snapshots (take_id → old path) to
#   storage/triptych/master_paths_before_relink.json before updating, and
#   touches only triptych_takes.master_path. Runs standalone (no Rails
#   boot). If `require "sqlite3"` fails outside the bundle, use:
#     cd <vamp root> && bundle exec ruby scripts/relink_master_paths.rb --apply

def self.description
  "Point triptych_takes.master_path at files that exist (MED file_path or " \
    "cold-tier storage_path), enabling v2 re-renders once the external " \
    "drive is remounted. Dry-run by default; --apply writes with a JSON " \
    "snapshot of the old values."
end

APPLY  = ARGV.include?("--apply")
ROOT   = File.expand_path("..", __dir__)
TRI_DB = File.join(ROOT, "storage", "db", "primary", "development.sqlite3")
MED_DB = ENV.fetch("TRIPTYCH_LEGACY_MED_DB_PATH", "/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/engines/triptych-engine/media/med_catalog_reference.db")

abort "triptych db not found at #{TRI_DB}" unless File.exist?(TRI_DB)
abort "MED catalog not found at #{MED_DB} (set TRIPTYCH_LEGACY_MED_DB_PATH to override)" unless File.exist?(MED_DB)

tri = SQLite3::Database.new(TRI_DB)
med = SQLite3::Database.new(MED_DB)

rows = tri.execute("SELECT id, med_entry_id, master_path FROM triptych_takes")
ok = 0
relink = []
still = []

rows.each do |id, med_entry_id, current|
  current = current.to_s
  if !current.empty? && File.exist?(current)
    ok += 1
    next
  end

  entry = med.execute(
    "SELECT file_path, storage_path FROM entries WHERE id = ? LIMIT 1",
    med_entry_id
  ).first
  candidates = [entry && entry[0], entry && entry[1]].compact
  found = candidates.find { |p| File.exist?(p) }

  if found
    relink << [id, current, found]
  else
    still << id
  end
end

puts "=" * 70
puts "takes total      : #{rows.size}"
puts "already reachable: #{ok}"
puts "relinkable       : #{relink.size}"
puts "still unreachable: #{still.size}"

if relink.any?
  puts "sample:"
  relink.first(5).each { |id, old, new| puts "  take #{id}:\n    old: #{old}\n    new: #{new}" }
end

if APPLY && relink.any?
  require "json"
  snap = File.join(ROOT, "storage", "triptych", "master_paths_before_relink.json")
  File.write(snap, JSON.pretty_generate(
    relink.map { |id, old, new| { "take_id" => id, "old" => old, "new" => new } }
  ))
  puts "snapshot of old paths → #{snap}"
  tri.transaction do
    relink.each do |id, _old, new|
      tri.execute("UPDATE triptych_takes SET master_path = ? WHERE id = ?", [new, id])
    end
  end
  puts "applied #{relink.size} updates"
elsif relink.any?
  puts "dry run — re-run with --apply to write"
else
  puts APPLY ? "(nothing to apply)" : "(nothing to relink — dry run)"
end
