#!/usr/bin/env ruby
# Smoke test for Triptych::Suno::Library + Report (no Rails boot needed).
#   ruby scripts/smoke_suno.rb
# Safe: read-only except one snapshot write under media/suno_snapshots/.

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "triptych/config"
require_relative "../app/services/triptych/suno/library"
require_relative "../app/services/triptych/suno/report"

def self.description
  "Smoke-tests the Suno export query service + dashboard report. " \
  "Usage: ruby scripts/smoke_suno.rb. Writes one snapshot file to " \
  "media/suno_snapshots/ (gitignored); otherwise read-only."
end

r = Triptych::Suno::Report.call
puts "stats: #{r[:stats].inspect}"
puts "rows: #{r[:rows].size} (total #{r[:total]})"
puts "playlists: #{r[:playlists].map { |p| [p[:id][-8, 8], p[:clip_count], p[:in_export]] }.inspect}"
puts "top genres: #{r[:genres].first(8).inspect}"
puts

fmt = "%-36s | v=%-2d like=%-2d unl=%-2d dl=%-5s stems=%-5s lyr=%-2d%s %s"
r[:rows].first(8).each do |s|
  rev = s[:lyrics_revised] ? "+rev" : ""
  puts format(fmt, s[:display][0, 36], s[:versions].size, s[:liked_count],
              s[:unlocked_count], s[:downloaded].inspect, s[:stemmed].inspect,
              s[:lyric_versions], rev, s[:genres].first(2).join(","))
end

lib = Triptych::Suno::Library.new
puts "\nfilter test (liked × tag=blues): #{lib.filter(lib.liked, tag: 'blues').size}"
puts "instrumental liked: #{lib.filter(lib.liked, instrumental: true).size}"

path = lib.snapshot!
puts "snapshot written: #{path}"
d = lib.diff_against_snapshot
puts "diff present: #{!d.nil?} | added=#{d ? d[:liked_added].size : '-'} removed=#{d ? d[:liked_removed].size : '-'} pl_changes=#{d ? d[:playlist_changes].size : '-'}"
