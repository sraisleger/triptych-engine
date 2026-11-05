#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"

# Prototype: single-pass fMP4 segmentation for the Triptych segmenter fix.
#
# Purpose:
#   The current Segmenter renders each ~6s segment as an INDEPENDENT AAC
#   re-encode (strip moov, patch tfdt). Measured on real data, that produces
#   a ~21ms overlap/garbage at EVERY segment boundary (per-encode AAC priming
#   placed at tfdt) plus a stray moof baked into init.mp4 — the periodic
#   audio dips in playback. The candidate fix renders the whole take in ONE
#   ffmpeg pass using an fMP4-capable muxer (dash, or hls with
#   -hls_segment_type fmp4), which shares a single init (ftyp+moov, priming
#   handled once) and writes moof+mdat segments with a CONTINUOUS timeline.
#   (ffmpeg 4.4 has no -segment_init_filename on the `segment` muxer, so the
#   dash/hls muxers are the validated routes.)
#
#   This script validates the muxer mechanics on a synthetic 18s sine
#   (no Rails, no DB, no MED) before the real Segmenter is modified:
#     1. init.mp4 must be a pure init (ftyp+moov only — no moof/mdat)
#     2. seg_0..N.m4s must exist, cut at the requested times
#     3. tfdt must be continuous across segments (no gaps/overlaps)
#     4. boundary hole/overlap must measure ~0 ms
#
# Usage:
#   ruby scripts/prototype_single_pass_segmenter.rb
#
# Safety:
#   Writes only to Dir.tmpdir/trip_proto. Read-only otherwise. Requires
#   ffmpeg/ffprobe on PATH. Cleans previous output on each run.

def self.description
  "Validate single-pass fMP4 segmentation (ffmpeg segment muxer) as fix for " \
    "periodic segment-boundary audio drops. Usage: ruby #{__FILE__}"
end

ROOT = File.join(Dir.tmpdir, "trip_proto")
DUR = 18.0
CUTS = [6.0, 11.5]

# ── MP4 box helpers (same parsing approach as diagnose_segment_gaps.rb) ─────

def each_box(data, offset, limit)
  while offset + 8 <= limit
    size = data[offset, 4].unpack1("N")
    break if size.nil? || size.zero? || offset + size > limit
    yield data[offset + 4, 4], offset, size
    offset += size
  end
end

def box_types(path)
  data = File.binread(path)
  out = []
  each_box(data, 0, data.bytesize) { |t, _o, _s| out << t }
  out
end

def init_info(path)
  data = File.binread(path)
  info = { timescale: nil, elst_media_time: nil }
  each_box(data, 0, data.bytesize) do |t, o, s|
    next unless t == "moov"
    each_box(data, o + 8, o + s) do |t2, o2, s2|
      next unless t2 == "trak"
      each_box(data, o2 + 8, o2 + s2) do |t3, o3, s3|
        if t3 == "edts"
          each_box(data, o3 + 8, o3 + s3) do |t4, o4, _s4|
            next unless t4 == "elst"
            version = data[o4 + 8].unpack1("C")
            field = version == 1 ? 8 : 4
            raw = data[o4 + 16 + field, field]
            info[:elst_media_time] = version == 1 ? raw.unpack1("q>") : raw.unpack1("l>")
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

def seg_info(path)
  data = File.binread(path)
  moofs = 0
  tfdts = []
  each_box(data, 0, data.bytesize) do |t, o, s|
    next unless t == "moof"
    moofs += 1
    each_box(data, o + 8, o + s) do |t2, o2, s2|
      next unless t2 == "traf"
      each_box(data, o2 + 8, o2 + s2) do |t3, o3, _s3|
        next unless t3 == "tfdt"
        version = data[o3 + 8].unpack1("C")
        tfdts << if version == 1
          data[o3 + 12, 8].unpack1("Q>")
        else
          data[o3 + 12, 4].unpack1("N")
        end
      end
    end
  end
  { moofs: moofs, tfdts: tfdts }
end

def probe_duration(path)
  out = IO.popen(
    ["ffprobe", "-v", "error", "-show_entries", "format=duration",
     "-of", "csv=p=0", path],
    &:read
  )
  out.strip.to_f
end

# ── Run ──────────────────────────────────────────────────────────────────────

FileUtils.rm_rf(ROOT)
FileUtils.mkdir_p(ROOT)

puts "== ffmpeg segment muxer flags available in this build =="
muxer_help = IO.popen(["ffmpeg", "-hide_banner", "-h", "muxer=segment"], &:read)
muxer_help.each_line do |line|
  puts line if line =~ /segment_init_filename|segment_format_options|segment_times |segment_start_number|segment_list_type/
end

builders = [
  ["A: dash muxer (fmp4, -seg_duration 6)", lambda { |dir|
    [
      "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
      "-f", "lavfi", "-i", "sine=frequency=440:duration=#{DUR}",
      "-vn",
      "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2",
      "-f", "dash",
      "-init_seg_name", "init.mp4",
      "-media_seg_name", 'seg_$Number$.m4s',
      "-seg_duration", "6",
      "-window_size", "0",
      "-extra_window_size", "0",
      "-remove_at_exit", "0",
      File.join(dir, "manifest.mpd")
    ]
  }],
  ["B: hls muxer (fmp4, -hls_time 6)", lambda { |dir|
    [
      "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
      "-f", "lavfi", "-i", "sine=frequency=440:duration=#{DUR}",
      "-vn",
      "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2",
      "-f", "hls",
      "-hls_segment_type", "fmp4",
      "-hls_time", "6",
      "-hls_list_size", "0",
      "-hls_playlist_type", "vod",
      "-hls_fmp4_init_filename", File.join(dir, "init.mp4"),
      "-hls_segment_filename", File.join(dir, "seg_%d.m4s"),
      File.join(dir, "playlist.m3u8")
    ]
  }]
]

results = builders.map do |name, builder|
  vdir = File.join(ROOT, name[0])
  FileUtils.mkdir_p(vdir)
  out, status = Open3.capture2e(*builder.call(vdir))
  { name: name, dir: vdir, cmd_status: status, cmd_out: out }
end

results.each do |r|
  puts "=" * 78
  puts "VARIANT #{r[:name]}"
  unless r[:cmd_status].success?
    puts "  ffmpeg FAILED:"
    puts r[:cmd_out].each_line.map { |l| "    #{l}" }.join
    next
  end

  init_path = File.join(r[:dir], "init.mp4")
  segs = Dir.glob(File.join(r[:dir], "seg_*.m4s")).sort_by { |f| File.basename(f)[/\d+/].to_i }
  puts "  files: #{Dir.children(r[:dir]).sort.join(', ')}"
  puts "  segment files: #{segs.size}"
  puts "  init boxes: #{box_types(init_path).join(', ')}"

  init_i = init_info(init_path)
  timescale = init_i[:timescale] || 48_000
  puts "  init timescale=#{timescale} elst media_time=#{init_i[:elst_media_time]}"

  manifest = Dir.glob(File.join(r[:dir], "*.{m3u8,mpd}")).first
  if manifest
    puts "  manifest: #{File.basename(manifest)}"
    File.readlines(manifest).grep(/#EXTINF|#EXT-X-MAP|SegmentTemplate|<S |initialization|startNumber/).first(16).each { |l| puts "    #{l.strip}" }
  end
  extinfs = manifest&.end_with?(".m3u8") ? File.readlines(manifest).grep(/^#EXTINF:/).map { |l| l[/#EXTINF:([\d.]+)/, 1].to_f } : []
  puts "  EXTINFs: #{extinfs.map { |d| d.round(3) }.inspect}" if extinfs.any?

  rows = []
  segs.each_with_index do |seg, i|
    info = seg_info(seg)
    cat = File.join(r[:dir], "cat_#{i}.mp4")
    File.binwrite(cat, File.binread(init_path) + File.binread(seg))
    dur = probe_duration(cat)
    File.delete(cat)
    tfdt_s = info[:tfdts].first.to_f / timescale
    span = dur - tfdt_s
    rows << { seq: i, moofs: info[:moofs], tfdt: tfdt_s, span: span, end: tfdt_s + span }
    puts format("  seg_%d: boxes=%s moofs=%d tfdt=%.4fs content=%.4fs end=%.4fs",
                i, box_types(seg).join("+"), info[:moofs], tfdt_s, span, tfdt_s + span)
  end

  holes = rows.each_cons(2).map do |a, b|
    ((b[:tfdt] - a[:end]) * 1000).round(2)
  end
  puts "  boundary holes (next tfdt − content end), ms: #{holes.inspect}"
  chain = File.join(r[:dir], "cat_all.mp4")
  File.binwrite(chain, File.binread(init_path) + segs.map { |s| File.binread(s) }.join)
  chain_dur = probe_duration(chain)
  File.delete(chain)
  puts format("  chain(init+all) duration: %.4fs (input was %.1fs)", chain_dur, DUR)

  pure_init = box_types(init_path) == %w[ftyp moov]
  ok_segs = segs.size == CUTS.size + 1
  ok_holes = holes.all? { |h| h.abs < 5 }
  puts "  CHECKS: init_pure=#{pure_init} seg_count_ok=#{ok_segs} holes_ok=#{ok_holes}"
  puts "  #{pure_init && ok_segs && ok_holes ? '>>> PASS' : '>>> FAIL'}"
end

puts "=" * 78
puts self.description if ARGV.include?("--help")
