#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"

# Repair v1 Triptych segments in place — no master files needed.
#
# Background:
#   The v1 pipeline encoded each ~6s segment as an INDEPENDENT AAC encode,
#   so every segment file begins with one encoder-priming frame (~21ms of
#   near-silence) placed at its tfdt. The previous segment's real audio
#   runs right up to (or ~21ms past) that tfdt, so MSE playback resolves
#   each boundary overlap by replacing real audio with the priming silence
#   — the periodic audible pop every ~6 seconds. The v1 init.mp4 also
#   carries a stray moof+mdat+mfra (baked in by the -frames:a 1 init render).
#
#   The proper fix (v2 single-pass render, Segmenter::PIPELINE_VERSION 2)
#   needs the master files, which currently sit on an unmounted external
#   drive. This script fixes the v1 cache directly:
#
#     init.mp4  — keep only ftyp+moov (drop the stray moof/mdat/mfra).
#     seg_0     — untouched (its priming at track start is harmless).
#     seg_N>=1  — remove the first trun sample entry (the priming frame),
#                 drop those payload bytes from mdat, and re-anchor tfdt to
#                 the PREVIOUS segment's exact content end (computed
#                 sequentially), so boundaries are sample-continuous.
#
#   Takes whose init is already pure ftyp+moov (v2 renders) are skipped.
#
# Idempotency/safety:
#   First real run backs up the whole segments tree to
#   storage/triptych/segments_v1_backup (.complete marker). Each take dir is
#   restored from that backup before surgery, so re-runs after a crash are
#   safe. Files with unexpected box structure are skipped and reported.
#
# Usage:
#   ruby scripts/repair_v1_segments.rb --dry            # report only, no writes
#   ruby scripts/repair_v1_segments.rb                  # all takes
#   ruby scripts/repair_v1_segments.rb --only <med_id>  # one take
#
# Safety: writes only under storage/triptych/segments (+ backup sibling
# directory). Does not touch the database, masters, or any other engine.

def self.description
  "Strip v1 per-segment priming frames + stray init fragment in place, " \
    "making segment boundaries sample-continuous (fixes ~6s playback pops " \
    "while the master drive is unmounted). Backup-first, dry-run capable."
end

ROOT    = File.expand_path("../storage/triptych/segments", __dir__)
BACKUP  = File.expand_path("../storage/triptych/segments_v1_backup", __dir__)
DRY     = ARGV.include?("--dry")
ONLY    = if (i = ARGV.index("--only"))
  ARGV[i + 1]
end

AAC_FRAME_SAMPLES = 1024

# ── box helpers ─────────────────────────────────────────────────────────────

def box_header(data, off)
  [data[off, 4].unpack1("N"), data[off + 4, 4]]
end

def top_boxes(data)
  out = []
  off = 0
  while off + 8 <= data.bytesize
    size, type = box_header(data, off)
    break if size.nil? || size.zero? || off + size > data.bytesize
    out << [type, off, size]
    off += size
  end
  out
end

# Keep ftyp+moov, drop everything else. Returns nil if already pure.
def strip_init(data)
  keep = +""
  had_moov = false
  top_boxes(data).each do |type, off, size|
    next unless type == "ftyp" || type == "moov"
    keep << data[off, size]
    had_moov ||= type == "moov"
  end
  return nil unless had_moov
  keep.bytesize < data.bytesize ? keep : nil
end

def init_is_v1?(data)
  types = top_boxes(data).map(&:first)
  types.include?("moof")
end

# Parse one moof+mdat segment. Returns a hash or [nil, reason].
def parse_segment(data)
  boxes = top_boxes(data)
  moofs = boxes.select { |t, _, _| t == "moof" }
  mdats = boxes.select { |t, _, _| t == "mdat" }
  return [nil, "expected 1 moof, got #{moofs.size}"] unless moofs.size == 1
  return [nil, "expected 1 mdat, got #{mdats.size}"] unless mdats.size == 1
  moof_off, moof_size = moofs[0][1], moofs[0][2]
  mdat_off, mdat_size = mdats[0][1], mdats[0][2]
  return [nil, "mdat not directly after moof"] unless mdat_off == moof_off + moof_size

  trafs = []
  o = moof_off + 8
  while o + 8 <= moof_off + moof_size
    sz, ty = box_header(data, o)
    break if sz.nil? || sz.zero? || o + sz > moof_off + moof_size
    trafs << [ty, o, sz]
    o += sz
  end
  trafs = trafs.select { |ty, _, _| ty == "traf" }
  return [nil, "expected 1 traf, got #{trafs.size}"] unless trafs.size == 1
  traf_off, traf_size = trafs[0][1], trafs[0][2]

  tfdt_off = nil
  trun_off = nil
  truns = 0
  o = traf_off + 8
  while o + 8 <= traf_off + traf_size
    sz, ty = box_header(data, o)
    break if sz.nil? || sz.zero? || o + sz > traf_off + traf_size
    tfdt_off = o if ty == "tfdt" && tfdt_off.nil?
    if ty == "trun"
      truns += 1
      trun_off = o if trun_off.nil?
    end
    o += sz
  end
  return [nil, "no tfdt in traf"] unless tfdt_off
  return [nil, "expected 1 trun, got #{truns}"] unless truns == 1

  # trun: size(4) type(4) ver+flags(4) sample_count(4) [data_offset(4)] [first_flags(4)] entries...
  trun_size = box_header(data, trun_off)[0]
  flags = data[trun_off + 8, 4].unpack1("N") & 0xFFFFFF
  sample_count = data[trun_off + 12, 4].unpack1("N")
  return [nil, "sample_count < 2"] if sample_count < 2
  return [nil, "trun has no data_offset"] unless flags & 0x000001 != 0
  return [nil, "first_sample_flags not supported"] if flags & 0x000004 != 0
  return [nil, "no per-sample size field"] if flags & 0x000200 == 0

  stride = 0
  stride += 4 if flags & 0x000100 != 0 # per-sample duration
  stride += 4 if flags & 0x000200 != 0 # per-sample size
  stride += 4 if flags & 0x000400 != 0 # per-sample flags
  stride += 4 if flags & 0x000800 != 0 # per-sample cts

  entries_off = trun_off + 16 + 4 # after data_offset
  return [nil, "trun entries overrun box"] if entries_off + sample_count * stride > trun_off + trun_size

  size_field = (flags & 0x000100 != 0) ? 4 : 0 # size follows duration if present
  first_frame_bytes = data[entries_off + size_field, 4].unpack1("N")

  tfdt_ver = data[tfdt_off + 8].unpack1("C")
  tfdt_val_off = tfdt_off + 12
  tfdt_bytes = tfdt_ver == 1 ? 8 : 4
  tfdt = if tfdt_ver == 1
    data[tfdt_val_off, 8].unpack1("Q>")
  else
    data[tfdt_val_off, 4].unpack1("N")
  end

  [{
    moof_off: moof_off, moof_size: moof_size,
    traf_off: traf_off, traf_size: traf_size,
    trun_off: trun_off, trun_size: trun_size,
    mdat_off: mdat_off, mdat_size: mdat_size,
    tfdt_val_off: tfdt_val_off, tfdt_bytes: tfdt_bytes, tfdt: tfdt,
    data_offset_off: trun_off + 16, data_offset: data[trun_off + 16, 4].unpack1("l>"),
    sample_count_off: trun_off + 12, sample_count: sample_count,
    entries_off: entries_off, stride: stride, first_frame_bytes: first_frame_bytes
  }, nil]
end

# Strip the first (priming) sample and re-anchor tfdt to new_tfdt (samples).
# Returns [new_bytes, nil] or [nil, reason].
def strip_first_frame(data, new_tfdt)
  seg, err = parse_segment(data)
  return [nil, err] if seg.nil?

  out = data.dup

  # 1) remove the priming frame's payload bytes from mdat (highest offsets first)
  payload = seg[:mdat_off] + 8
  return [nil, "frame bytes exceed mdat"] if seg[:first_frame_bytes] <= 0 || payload + seg[:first_frame_bytes] > seg[:mdat_off] + seg[:mdat_size]
  out[payload, seg[:first_frame_bytes]] = ""
  out[seg[:mdat_off], 4] = [seg[:mdat_size] - seg[:first_frame_bytes]].pack("N")

  # 2) remove the first trun sample entry (shrinks moof by stride)
  out[seg[:entries_off], seg[:stride]] = ""

  # 3) fixed-size patches (offsets unaffected by the two deletions above)
  out[seg[:sample_count_off], 4] = [seg[:sample_count] - 1].pack("N")
  # The removed frame's payload bytes cancel out of the relative offset:
  # frame2's absolute position moved left by (stride + F), but the anchor
  # (moof start) is unchanged while the payload also lost F bytes ahead of
  # it — net relative shift is just − stride.
  new_data_offset = seg[:data_offset] - seg[:stride]
  out[seg[:data_offset_off], 4] = [new_data_offset].pack("l>")
  # shrink all three enclosing boxes: trun, traf, moof
  out[seg[:trun_off], 4] = [seg[:trun_size] - seg[:stride]].pack("N")
  out[seg[:traf_off], 4] = [seg[:traf_size] - seg[:stride]].pack("N")
  out[seg[:moof_off], 4] = [seg[:moof_size] - seg[:stride]].pack("N")
  case seg[:tfdt_bytes]
  when 8 then out[seg[:tfdt_val_off], 8] = [new_tfdt].pack("Q>")
  when 4 then out[seg[:tfdt_val_off], 4] = [new_tfdt].pack("N")
  end

  [out, nil]
end

# ── main ────────────────────────────────────────────────────────────────────

stats = { takes: 0, v2_skipped: 0, inits: 0, segs: 0, seg0: 0, seg_skips: 0, errors: [] }

unless DRY
  if File.exist?(File.join(BACKUP, ".complete"))
    # full backup already made
  else
    puts "creating full backup at #{BACKUP} ..."
    FileUtils.rm_rf(BACKUP)
    FileUtils.cp_r(ROOT, BACKUP)
    File.write(File.join(BACKUP, ".complete"), "v1 segment backup #{Time.now.utc}")
  end
end

take_ids = Dir.children(ROOT).select { |d| File.directory?(File.join(ROOT, d)) }.sort
take_ids = take_ids.select { |d| d == ONLY } if ONLY
abort "no matching take directory under #{ROOT}" if take_ids.empty?

take_ids.each do |med_id|
  dir = File.join(ROOT, med_id, "masters")
  next unless File.directory?(dir)
  bdir = File.join(BACKUP, med_id, "masters")

  # Idempotency: restore this take from the backup before surgery.
  if !DRY && File.directory?(bdir)
    FileUtils.rm_rf(File.join(ROOT, med_id))
    FileUtils.cp_r(File.join(BACKUP, med_id), File.join(ROOT, med_id))
  end

  init_path = File.join(dir, "init.mp4")
  unless File.exist?(init_path)
    stats[:errors] << "#{med_id}: no init.mp4"
    next
  end
  init_data = File.binread(init_path)
  unless init_is_v1?(init_data)
    stats[:v2_skipped] += 1
    next
  end

  fixed_init = strip_init(init_data)
  if fixed_init
    File.binwrite(init_path, fixed_init) unless DRY
    stats[:inits] += 1
  end

  segs = Dir.glob(File.join(dir, "seg_*.m4s")).sort_by { |f| File.basename(f)[/\d+/].to_i }
  prev_end = nil
  segs.each_with_index do |path, i|
    data = File.binread(path)
    seg, err = parse_segment(data)
    if seg.nil?
      stats[:seg_skips] += 1
      stats[:errors] << "#{med_id}/#{File.basename(path)}: #{err}"
      prev_end = nil # can't continue the chain reliably
      next
    end

    if i.zero? || prev_end.nil?
      # seg_0 (or first after a parse failure): untouched, priming stays.
      prev_end = seg[:tfdt] + seg[:sample_count] * AAC_FRAME_SAMPLES
      stats[:seg0] += 1
      next
    end

    new_tfdt = prev_end
    fixed, ferr = strip_first_frame(data, new_tfdt)
    if ferr
      stats[:seg_skips] += 1
      stats[:errors] << "#{med_id}/#{File.basename(path)}: #{ferr}"
      # fall back: treat this file as-is so the chain continues
      prev_end = seg[:tfdt] + seg[:sample_count] * AAC_FRAME_SAMPLES
      next
    end

    File.binwrite(path, fixed) unless DRY
    stats[:segs] += 1
    prev_end = new_tfdt + (seg[:sample_count] - 1) * AAC_FRAME_SAMPLES
  end
  stats[:takes] += 1
end

puts "=" * 70
puts DRY ? "DRY RUN — no files written" : "REPAIR COMPLETE"
puts "takes processed : #{stats[:takes]}"
puts "v2 takes skipped: #{stats[:v2_skipped]}"
puts "inits stripped  : #{stats[:inits]}"
puts "segs repaired   : #{stats[:segs]}"
puts "segs left as-is : #{stats[:seg0]} (track starts / chain resets)"
puts "segs skipped    : #{stats[:seg_skips]}"
if stats[:errors].any?
  puts "errors (first 12):"
  stats[:errors].first(12).each { |e| puts "  ! #{e}" }
end
