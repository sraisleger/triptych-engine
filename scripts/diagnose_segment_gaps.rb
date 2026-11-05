#!/usr/bin/env ruby
# frozen_string_literal: true

require "tmpdir"

# Diagnose timeline gaps between consecutive Triptych HLS segments.
#
# Purpose:
#   The media player exhibits a short audio drop (~150-250ms by ear) every
#   5-6 seconds. This script inspects the rendered fMP4 segments in
#   storage/triptych/segments/<med_entry_id>/masters/ and measures, at every
#   segment boundary, the hole between where one segment's audio content
#   ends and where the next segment's tfdt says the timeline resumes.
#   MSE/hls.js appends fragments by tfdt, so any mismatch is heard as a gap.
#
# Usage:
#   ruby scripts/diagnose_segment_gaps.rb [--recent N] [--segs K] [med_id|/abs/masters/dir ...]
#   - No args: measures the 3 most-recently-played segment dirs.
#   - --recent N : measure the N most-recently-played dirs.
#   - --segs K   : measure first K segments per dir (default 8).
#   - Positional args: med_entry_id(s) or absolute masters dir path(s).
#   - Prints: init timescale/edit-list, per-segment moof count / tfdt /
#     actual content span / worst intra-file frame gap, and the
#     per-boundary hole in milliseconds.
#
# Safety:
#   Read-only. Writes temporary concat files to Dir.tmpdir only.
#   Requires ffprobe on PATH. No Rails, no gems, no DB writes.

def self.description
  "Measure per-boundary timeline holes in Triptych HLS segments (read-only diagnostic). " \
    "Usage: ruby #{__FILE__} [--recent N] [--segs K] [med_id | /abs/masters/dir ...]"
end

SEGMENTS_ROOT = File.expand_path("../storage/triptych/segments", __dir__)
AAC_TIMESCALE_FALLBACK = 48_000

# ── MP4 box parsing ─────────────────────────────────────────────────────────

def each_box(data, offset, limit)
  while offset + 8 <= limit
    size = data[offset, 4].unpack1("N")
    break if size.zero? || offset + size > limit
    type = data[offset + 4, 4]
    yield type, offset, size
    offset += size
  end
end

def parse_init(path)
  data = File.binread(path)
  info = { timescale: nil, elst_media_time: nil, elst_entries: 0 }
  each_box(data, 0, data.bytesize) do |type, off, size|
    next unless type == "moov"
    each_box(data, off + 8, off + size) do |t2, o2, s2|
      next unless t2 == "trak"
      each_box(data, o2 + 8, o2 + s2) do |t3, o3, s3|
        if t3 == "edts"
          each_box(data, o3 + 8, o3 + s3) do |t4, o4, s4|
            next unless t4 == "elst"
            version = data[o4 + 8].unpack1("C")
            entries = data[o4 + 12, 4].unpack1("N")
            field = version == 1 ? 8 : 4
            media_time_raw = data[o4 + 16 + field, field]
            media_time = version == 1 ? media_time_raw.unpack1("q>") : media_time_raw.unpack1("l>")
            info[:elst_media_time] = media_time
            info[:elst_entries] = entries
          end
        elsif t3 == "mdia"
          each_box(data, o3 + 8, o3 + s3) do |t4, o4, _s4|
            next unless t4 == "mdhd"
            version = data[o4 + 8].unpack1("C")
            info[:timescale] = data[o4 + (version == 1 ? 28 : 20), 4].unpack1("N")
          end
        end
      end
    end
  end
  info
end

def parse_segment(path)
  data = File.binread(path)
  result = { moofs: 0, tfdts: [], first_trun_samples: nil }
  each_box(data, 0, data.bytesize) do |type, off, size|
    next unless type == "moof"
    result[:moofs] += 1
    each_box(data, off + 8, off + size) do |t2, o2, s2|
      next unless t2 == "traf"
      each_box(data, o2 + 8, o2 + s2) do |t3, o3, _s3|
        case t3
        when "tfdt"
          version = data[o3 + 8].unpack1("C")
          result[:tfdts] << if version == 1
            data[o3 + 12, 8].unpack1("Q>")
          else
            data[o3 + 12, 4].unpack1("N")
          end
        when "trun"
          version = data[o3 + 8].unpack1("C")
          flags = data[o3 + 8, 3].unpack1("N") & 0xFFFFFF
          sample_count = data[o3 + 12, 4].unpack1("N")
          result[:first_trun_samples] = sample_count if result[:first_trun_samples].nil?
          _ = version; _ = flags
        end
      end
    end
  end
  result
end

# Media content span via frame count (AAC frames = 1024 samples each).
# Frame counts ignore edit-list presentation trimming, so spans line up with
# raw tfdt values for both the legacy and single-pass pipelines.
def content_span_seconds(cat_path, timescale)
  out = IO.popen(
    ["ffprobe", "-v", "error", "-select_streams", "a:0", "-count_frames",
     "-show_entries", "stream=nb_read_frames", "-of", "csv=p=0", cat_path],
    &:read
  )
  frames = out.strip.to_i
  return [nil, nil] if frames.zero?
  [frames * 1024.0 / timescale, nil]
end

# ── Measurement & reporting ──────────────────────────────────────────────

def measure_dir(dir, max_segs)
  init_path = File.join(dir, "init.mp4")
  seg_files = Dir.glob(File.join(dir, "seg_*.m4s")).sort_by do |f|
    File.basename(f).scan(/\d+/).first.to_i
  end
  
  r = { dir: dir, init: nil, seg_files: seg_files, stats: [], error: nil }
  if File.exist?(init_path)
    r[:init] = parse_init(init_path)
  else
    r[:error] = "init.mp4 missing"
    return r
  end

  if seg_files.empty?
    r[:error] = "no segment files"
    return r
  end

  timescale = r[:init][:timescale] || AAC_TIMESCALE_FALLBACK
  tmpdir = File.join(Dir.tmpdir, "trip_diag")
  Dir.mkdir(tmpdir) unless Dir.exist?(tmpdir)
  seg_files.first(max_segs).each_with_index do |seg, i|
    info = parse_segment(seg)
    cat = File.join(tmpdir, "cat_#{Process.pid}_#{i}.mp4")
    File.binwrite(cat, File.binread(init_path) + File.binread(seg))
    span, max_frame_gap = content_span_seconds(cat, timescale)
    File.delete(cat)
    r[:stats] << { seq: i, moofs: info[:moofs], tfdts: info[:tfdts],
                   tfdt: info[:tfdts].first.to_f / timescale,
                   span: span, max_frame_gap: max_frame_gap }
  end
  r
end

def report(r)
  puts "=" * 78
  if r[:error]
    puts "#{r[:dir]} — ERROR: #{r[:error]}"
    return
  end
  timescale = r[:init][:timescale] || AAC_TIMESCALE_FALLBACK
  puts r[:dir]
  puts format("  segments=%d  timescale=%d  elst entries=%d priming=%s (%sms)",
              r[:seg_files].size, timescale, r[:init][:elst_entries],
              r[:init][:elst_media_time],
              (r[:init][:elst_media_time].to_f / timescale * 1000).round(1))
  stats = r[:stats]
  puts format("  %-4s %-6s %-11s %-10s %-11s %-11s", "seq", "moofs", "tfdt(s)", "span(s)", "end(s)", "maxFrmGap")
  stats.each do |s|
    span_txt = s[:span] ? format("%.3f", s[:span]) : "?"
    end_txt = s[:span] ? format("%.3f", s[:tfdt] + s[:span]) : "?"
    gap_txt = s[:max_frame_gap] ? format("%.1f", s[:max_frame_gap]) : "?"
    gap_flag = (s[:max_frame_gap] || 0) > 0.04 ? "  <<<< INTRA-FILE HOLE" : ""
    puts format("  %-4d %-6d %-11.3f %-10s %-11s %-11s%s",
                s[:seq], s[:moofs], s[:tfdt], span_txt, end_txt, gap_txt, gap_flag)
    if s[:moofs] > 1
      puts "       ! multiple moofs; tfdts (s): #{s[:tfdts].map { |t| (t.to_f / timescale).round(3) }.join(', ')}"
    end
  end

  holes = []
  stats.each_cons(2) do |a, b|
    next if a[:span].nil? || b[:span].nil?
    holes << { from: a[:seq], to: b[:seq],
               ms: ((b[:tfdt] - (a[:tfdt] + a[:span])) * 1000).round(1) }
  end
  
  puts "  Boundary holes (next tfdt − content end), ms:"
  
  holes.each do |h|
    flag = h[:ms] > 40 ? "  <<<< DROP" : (h[:ms] < -40 ? "  <<<< OVERLAP" : "")
    puts format("    seg %d → %d : %+.1f%s", h[:from], h[:to], h[:ms], flag)
  end
  
  abs = holes.map { |h| h[:ms].abs }.reject(&:zero?)
  
  if holes.empty?
    puts "  VERDICT: not enough measurable boundaries (spans missing — ffprobe failures)"
  else
    puts format("  VERDICT: %d boundaries measured, worst |hole| = %.1f ms, median |hole| = %s ms",
                holes.size, holes.map { |h| h[:ms].abs }.max,
                abs.sort[abs.size / 2] || 0.0)
  end
end

# ── Dispatch ────────────────────────────────────────────────────────────────

def played_dirs(limit)
  candidates = Dir.glob(File.join(SEGMENTS_ROOT, "*", "masters")).select do |d|
    File.exist?(File.join(d, "init.mp4")) && !Dir.glob(File.join(d, "seg_*.m4s")).empty?
  end
  candidates
    .sort_by { |d| Dir.glob(File.join(d, "seg_*.m4s")).map { |f| File.atime(f) }.max }
    .last(limit).reverse
end

if ARGV.include?("--help")
  puts self.description
  exit
end

args = ARGV.dup
recent = 3
max_segs = 8

if (m = args.index("--recent"))
  recent = args[m + 1].to_i
  args.slice!(m, 2)
end

if (m = args.index("--segs"))
  max_segs = args[m + 1].to_i
  args.slice!(m, 2)
end

dirs = if args.reject { |a| a.start_with?("--") }.empty?
         played_dirs(recent)
       else
         args.map do |a|
           a.include?("/") ? File.expand_path(a) : File.join(SEGMENTS_ROOT, a, "masters")
         end
       end

abort "No rendered takes found (no dir with init + segments)" if dirs.empty?

dirs.each do |d|
  unless Dir.exist?(d)
    puts "=" * 78
    puts "#{d} — ERROR: dir not found"
    next
  end
  report(measure_dir(d, max_segs))
end
