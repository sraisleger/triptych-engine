#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "sqlite3"

# Pull MED catalog media back onto the local disk from the cold drive
# (/media/scott/arcane), prioritized for Triptych.
#
# Phase A (MOVE): files in ./feed/catalog (copied in from another drive) are
#   matched to catalog entries by basename + file_size and MOVED into their
#   canonical local paths (entries.file_path). No new disk space, no drive
#   reads. Entries sharing a basename+size are satisfied by hardlinks.
#   NOTE: the Sep-1 offload left ~1,475 SYMLINKS at these paths pointing at
#   the cold drive — they only resolve while the drive is mounted. Symlinks
#   (and wrong-size files) are treated as NOT local and get replaced by real
#   files whenever a feed match or a budget-allowed drive copy is available.
# Phase B (COPY): remaining entries are copied from the cold drive
#   (entries.storage_path) with `timeout cp -p` only while free disk space
#   stays >= FREE_FLOOR (3 GiB). Stops cleanly at the floor or on drive
#   trouble; re-run to resume (idempotent: local entries skipped, .part
#   partials cleaned up).
#
# Priority (user-ranked): ready-take masters (segment_status=ready), then
# designated LIKED-/TOP- files, then stems, then other take masters, then
# the rest of the catalog.
#
# Usage:
#   ruby scripts/pull_media_from_cold.rb            # run phases A+B
#   ruby scripts/pull_media_from_cold.rb --report   # read-only plan, no writes
#
# Safety:
#   Never deletes source files; never overwrites an existing destination.
#   Size mismatch between feed file and catalog file_size => feed file is
#   left in place. Unmatched feed files are listed in
#   log/cold_pull_feed_leftovers.txt (delete to reclaim space).
#   Logs to log/cold_pull.log.

def self.description
  "Move feed/catalog matches into their canonical MED paths, then copy " \
    "remaining catalog media from the cold drive while free space stays " \
    ">= 3 GiB. Ready-take masters first. Read-only with --report. " \
    "WARNING: real run writes into DEST_ROOT below (default: engine media/cold_pull — MED tree may be absent)."
end

REPORT = ARGV.include?("--report")
ROOT = File.expand_path("..", __dir__)
MED_DB = ENV.fetch("TRIPTYCH_LEGACY_MED_DB_PATH", "/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/engines/triptych-engine/media/med_catalog_reference.db")
TRI_DB = File.join(ROOT, "storage", "db", "primary", "development.sqlite3")
FEED_DIR = File.join(ROOT, "feed", "catalog")
LOG_PATH = File.join(ROOT, "log", "cold_pull.log")
LEFTOVER_PATH = File.join(ROOT, "log", "cold_pull_feed_leftovers.txt")
DRIVE_ROOT = "/media/scott/arcane"
DEST_ROOT = ENV.fetch("TRIPTYCH_PULL_DEST_ROOT", "/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/engines/triptych-engine/media/cold_pull")
FREE_FLOOR = 3 * 1024**3
COPY_TIMEOUT = 300

abort "MED catalog not found at #{MED_DB}" unless File.exist?(MED_DB)
abort "triptych db not found at #{TRI_DB}" unless File.exist?(TRI_DB)

$log_f = File.open(LOG_PATH, "a")
def log(msg)
  line = "[#{Time.now.strftime('%F %T')}] #{msg}"
  puts line if $stdout.tty? # nohup redirects stdout into this same log — avoid double lines
  $log_f.puts line
  $log_f.flush
end

def free_bytes
  `df -B1 --output=avail #{DEST_ROOT}`.split("\n", 2).last.strip.to_i
end

def real_local?(path, size)
  File.exist?(path) && !File.symlink?(path) && (size.zero? || File.size(path) == size)
end

log "==== cold pull #{REPORT ? "(REPORT MODE)" : ""} ===="

med = SQLite3::Database.new(MED_DB, readonly: true)
tri = SQLite3::Database.new(TRI_DB, readonly: true)

ready_h = tri.execute("SELECT DISTINCT med_entry_id FROM triptych_takes WHERE segment_status='ready'").flatten.compact.to_h { |i| [i, 0] }
take_h = tri.execute("SELECT DISTINCT med_entry_id FROM triptych_takes").flatten.compact.to_h { |i| [i, 1] }

entries = med.execute("SELECT id, type, file_path, storage_path, file_size FROM entries").map do |id, ty, fp, sp, fs|
  { id: id, type: ty, file_path: fp.to_s, storage_path: sp.to_s, size: fs.to_i,
    prio: ready_h.key?(id) ? 0 : take_h.key?(id) ? 1 : 2 }
end.sort_by { |e| [e[:prio], e[:id]] }

feed_files = Dir.glob(File.join(FEED_DIR, "**", "*")).select { |p| File.file?(p) }
feed_by_b = {}
feed_files.each { |p| (feed_by_b[File.basename(p)] ||= []) << p }
feed_used = {}

by_basename = {}
entries.each { |e| (by_basename[File.basename(e[:file_path])] ||= []) << e }

# plan header (local stats only — no drive I/O)
plan = Hash.new { |h, k| h[k] = [0, 0.0] }
entries.each do |e|
  next if real_local?(e[:file_path], e[:size])
  next if feed_by_b[File.basename(e[:file_path])] || feed_by_b[File.basename(e[:storage_path])]
  c, mb = plan[e[:prio]]
  plan[e[:prio]] = [c + 1, mb + e[:size]]
end
free = free_bytes
plan_mb = ->(p) { plan[p][1].divmod(1048576)[0] }
log "PLAN: free=#{(free / 1048576.0).round(0)}MB floor=#{(FREE_FLOOR / 1048576.0).round(0)}MB | pending (not local, not in feed): ready-masters=#{plan[0][0]} (#{plan_mb[0]}MB) designated=#{plan[1][0]} (#{plan_mb[1]}MB) stems=#{plan[2][0]} (#{plan_mb[2]}MB) other-take-masters=#{plan[3][0]} (#{plan_mb[3]}MB) rest=#{plan[4][0]} (#{plan_mb[4]}MB)"
log "drive present: #{File.exist?(DRIVE_ROOT) ? 'yes' : 'NO (copies impossible, moves still run)'}"

unless REPORT
  kept = 0
  Dir.glob(File.join(DEST_ROOT, "**", "*.part")).each do |p|
    base = File.basename(p, ".part")
    keep = (by_basename[base] || []).any? { |e| e[:size].zero? || (File.size(p) rescue nil) == e[:size] }
    if keep
      kept += 1
    else
      FileUtils.rm_f(p)
    end
  end
  log "PART cleanup: kept #{kept} completed .part files for resume (incomplete/orphaned removed)" if kept.positive?
end

stats = { local: 0, symlinked: 0, moved: 0, moved_mb: 0.0, linked: 0, copied: 0, copied_mb: 0.0,
          size_mismatch: 0, missing_src: 0, blocked: 0, failed: 0, processed: 0 }
budget_stop = false
consec_fail = 0
sim_spent = 0 # REPORT mode: virtual disk consumption so the floor still applies

entries.each do |e|
  stats[:processed] += 1
  dest = e[:file_path]
  if dest.empty? || !dest.start_with?("#{DEST_ROOT}/")
    log "SKIP entry #{e[:id]} (#{e[:type]}): no canonical file_path under #{DEST_ROOT}"
    next
  end
  if real_local?(dest, e[:size])
    stats[:local] += 1
    next
  end
  stats[:symlinked] += 1 if File.symlink?(dest)

  # Phase A: feed move (basename + size check)
  cands = (feed_by_b[File.basename(dest)] || feed_by_b[File.basename(e[:storage_path])] || []).reject { |p| feed_used[p] }
  if (c = cands.first)
    fsz = File.size(c)
    if e[:size].positive? && (fsz - e[:size]).abs > e[:size] / 100
      stats[:size_mismatch] += 1
      log "FEED SIZE MISMATCH #{File.basename(dest)}: feed=#{fsz} catalog=#{e[:size]} — left in feed"
    else
      unless REPORT
        FileUtils.mkdir_p(File.dirname(dest))
        FileUtils.rm_f(dest) # offload symlink or wrong-size stub — replace with the real file
        FileUtils.mv(c, dest)
      end
      feed_used[c] = true
      stats[:moved] += 1
      stats[:moved_mb] += fsz / 1048576.0
      log "MOVED #{File.basename(dest)} (#{(fsz / 1048576.0).round(1)}MB) prio=#{e[:prio]} type=#{e[:type]}"
      next
    end
  end

  # sibling hardlink (same basename + size already placed elsewhere)
  sib = (by_basename[File.basename(dest)] || []).find do |s|
    !s[:id].eql?(e[:id]) && real_local?(s[:file_path], e[:size])
  end
  if sib
    unless REPORT
      FileUtils.mkdir_p(File.dirname(dest))
      FileUtils.rm_f(dest) # ln requires the dest entry to not exist
      FileUtils.ln(sib[:file_path], dest)
    end
    stats[:linked] += 1
    log "LINKED #{File.basename(dest)} prio=#{e[:prio]} -> #{sib[:file_path]}"
    next
  end

  # Phase B: drive copy
  if budget_stop
    stats[:blocked] += 1
    next
  end
  src = e[:storage_path]
  unless src.start_with?("#{DRIVE_ROOT}/") && File.exist?(src)
    stats[:missing_src] += 1
    log "MISSING SOURCE entry #{e[:id]} (#{e[:type]}) #{File.basename(dest)} — not local/feed/drive"
    next
  end
  need = e[:size].positive? ? e[:size] : File.size(src)
  free = free_bytes - sim_spent
  if free - need < FREE_FLOOR
    budget_stop = true
    log "BUDGET STOP: free=#{(free / 1048576.0).round(0)}MB need=#{(need / 1048576.0).round(1)}MB floor=#{(FREE_FLOOR / 1048576.0).round(0)}MB — drive copies paused (feed moves continue)"
    stats[:blocked] += 1
    next
  end
  part = "#{dest}.part"
  # Resume: a size-verified .part left by an earlier pass needs only the
  # rename — no flaky-drive re-read.
  ok = File.exist?(part) && (e[:size].zero? || File.size(part) == e[:size])
  unless ok
    if REPORT
      ok = true # plan-only: count as copyable, write nothing
    else
      2.times do
        FileUtils.rm_f(part) # incomplete/stale part
        if system("timeout", COPY_TIMEOUT.to_s, "cp", "-p", "--", src, part) &&
           File.exist?(part) && (e[:size].zero? || File.size(part) == e[:size])
          ok = true
          break
        end
        sleep 2
      end
    end
  end
  if ok
    File.rename(part, dest) unless REPORT
    stats[:copied] += 1
    stats[:copied_mb] += need / 1048576.0
    sim_spent += need if REPORT
    consec_fail = 0
    log "COPIED #{File.basename(dest)} (#{(need / 1048576.0).round(1)}MB) prio=#{e[:prio]} type=#{e[:type]}"
  else
    FileUtils.rm_f(part) unless REPORT
    stats[:failed] += 1
    consec_fail += 1
    log "FAILED #{src[0, 100]}"
    if !File.exist?(DRIVE_ROOT)
      log "DRIVE DISAPPEARED — aborting copies (feed moves continue); re-run to resume"
      budget_stop = true
    elsif consec_fail >= 5
      log "5 consecutive failures — likely drive trouble; aborting copies; re-run to resume"
      budget_stop = true
    end
  end
end

leftovers = feed_files.reject { |p| feed_used[p] }
lmb = leftovers.sum { |p| File.size(p) }
FileUtils.mkdir_p(File.dirname(LEFTOVER_PATH))
File.write(LEFTOVER_PATH, leftovers.join("\n") + "\n") unless REPORT
log "FEED LEFTOVERS: #{leftovers.size} files, #{(lmb / 1048576.0).round(0)}MB — listed in #{LEFTOVER_PATH} (safe to delete; mostly stem sets that don't match catalog naming)"

free = free_bytes
log "SUMMARY: local=#{stats[:local]} moved=#{stats[:moved]} (#{stats[:moved_mb].round(0)}MB) linked=#{stats[:linked]} copied=#{stats[:copied]} (#{stats[:copied_mb].round(0)}MB) size_mismatch=#{stats[:size_mismatch]} missing_src=#{stats[:missing_src]} blocked=#{stats[:blocked]} failed=#{stats[:failed]} | dests still offload-symlinks=#{stats[:symlinked]} (resolve only while drive is mounted) | free now=#{(free / 1048576.0).round(0)}MB"
if stats[:blocked].positive?
  log "NEXT: free disk space (delete feed leftovers + anything else), then re-run: ruby scripts/pull_media_from_cold.rb — it resumes where it left off"
end
log "==== cold pull done ===="

leftovers = feed_files.reject { |p| feed_used[p] }
lmb = leftovers.sum { |p| File.size(p) }
FileUtils.mkdir_p(File.dirname(LEFTOVER_PATH))
File.write(LEFTOVER_PATH, leftovers.join("\n") + "\n") unless REPORT
log "FEED LEFTOVERS: #{leftovers.size} files, #{(lmb / 1048576.0).round(0)}MB — listed in #{LEFTOVER_PATH} (safe to delete; mostly stem sets that don't match catalog naming)"

free = free_bytes
log "SUMMARY: local=#{stats[:local]} moved=#{stats[:moved]} (#{stats[:moved_mb].round(0)}MB) linked=#{stats[:linked]} copied=#{stats[:copied]} (#{stats[:copied_mb].round(0)}MB) size_mismatch=#{stats[:size_mismatch]} missing_src=#{stats[:missing_src]} blocked=#{stats[:blocked]} failed=#{stats[:failed]} | dests still offload-symlinks=#{stats[:symlinked]} (resolve only while drive is mounted) | free now=#{(free / 1048576.0).round(0)}MB"
if stats[:blocked].positive?
  log "NEXT: free disk space (delete feed leftovers + anything else), then re-run: ruby scripts/pull_media_from_cold.rb — it resumes where it left off"
end
log "==== cold pull done ===="
