#!/usr/bin/env ruby
# Merge an album's STEMS/<song>/ subfolders into the matching song folders
# as a `stems/` directory, so each song folder holds the master + its stems.
#
#   ruby scripts/merge_stems.rb                      # dry run on MEANTIME
#   ruby scripts/merge_stems.rb --apply              # do it
#   ruby scripts/merge_stems.rb data/CATALOG/ALBUMS/WHATEVER --apply
#
# Dry-run by default — prints the planned moves plus every anomaly:
# loose files in STEMS/, stems dirs with no song folder, song folders with
# no stems, stems dirs that are empty, and existing stems/ conflicts.

require "fileutils"
require "pathname"

apply   = ARGV.delete("--apply")
album   = ARGV.first || "data/CATALOG/ALBUMS/MEANTIME"
root    = Pathname.new(album).expand_path
stems   = root.join("STEMS")

abort "album dir not found: #{root}" unless root.directory?
abort "STEMS dir not found: #{stems}"  unless stems.directory?

norm = ->(name) { name.downcase.gsub(/[^a-z0-9]+/, "_").gsub(/\A_|_\z/, "") }

song_dirs = root.children.select(&:directory?).reject { |d| d.basename.to_s == "STEMS" }
by_exact  = song_dirs.to_h { |d| [d.basename.to_s, d] }
by_norm   = song_dirs.group_by { |d| norm.call(d.basename.to_s) }

moved = []
unmatched, loose, empties, conflicts = [], [], [], []

stems.children.sort.each do |entry|
  name = entry.basename.to_s

  unless entry.directory?
    loose << name
    next
  end

  target = by_exact[name] || by_norm[norm.call(name)]&.first

  if target.nil?
    unmatched << name
  elsif target.join("stems").exist?
    conflicts << name
  else
    dest = target.join("stems")
    empty = entry.children.empty?
    puts "#{apply ? 'MOVE' : 'plan'}: #{name}/ -> #{target.basename}/stems#{'  (empty dir)' if empty}"
    FileUtils.mv(entry, dest) if apply
    (empty ? empties : moved) << name
  end
end

missing = song_dirs.map { |d| d.basename.to_s } - (moved + empties + conflicts)

puts "\n#{'─' * 60}"
puts "#{apply ? 'applied' : 'dry run'} — #{root}"
puts "  moved (with stems):  #{moved.size}"
puts "  moved (empty):       #{empties.size}"
puts "  conflicts (stems/ already exists): #{conflicts.size}"
puts "  unmatched stems dirs:  #{unmatched.empty? ? 'none' : unmatched.join(', ')}"
puts "  song dirs w/o stems:   #{missing.empty? ? 'none' : missing.join(', ')}"
puts "  loose files left in STEMS/: #{loose.empty? ? 'none' : loose.join(', ')}"
puts "\nRun with --apply to execute." unless apply
puts "STEMS/ retains only loose files; remove it when ready." if apply && loose.any?
