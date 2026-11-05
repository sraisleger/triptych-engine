# Init-segment + fragment-timeline compatibility probe (album-variants spec
# §5.4, tracker P3 "init byte-compat"). The flat album playlist originally
# declared one #EXT-X-MAP init for all takes; the byte-compat assert failed
# (9 unique digests). This script answers the two questions that decide the
# fix, with box-level evidence:
#
#   A) Are the init.mp4 differences benign (muxer creation/modification
#      timestamps, per-take mvhd/tkhd/mdhd durations, mehd fragment duration)
#      or structural (stsd/ASC, timescale, channel config)?
#   B) Do per-take fragment decode timelines (tfdt) restart near 0 — i.e.
#      would a flat concat without #EXT-X-DISCONTINUITY collide at every
#      track boundary in MSE (non-monotonic MediaDecodeTimeKey)?
#
# Usage:  bin/rails runner scripts/compare_init_segments.rb
# Safety: purely read-only — parses bytes on disk, writes nothing.

require "digest"

class InitCompare
  CONTAINERS = %w[moov trak mdia minf stbl dinf udta mvex moof traf].freeze

  def self.description
    "Read-only box-level compare of init.mp4 (raw + normalized: muxer timestamps and per-take " \
      "durations zeroed) across all variant-resolved album takes, plus a tfdt probe of each " \
      "take's first/last fragment. Run: bin/rails runner scripts/compare_init_segments.rb."
  end

  def self.run
    album = Triptych::Album.live.order(:id).first
    raise "no live album — seed first: bin/rails runner scripts/seed_demo_album.rb" unless album

    takes = {}
    album.variants_ordered.each do |variant|
      previous_take_id = nil
      album.tracks_ordered.each do |track|
        r = Triptych::Albums::VariantResolver.resolve(
          track: track, variant: variant, previous_take_id: previous_take_id
        )
        previous_take_id = r.take&.id
        next unless r.take
        takes[[variant.key, track.position]] = r.take
      end
    end

    puts "== A) init.mp4 box compare (#{takes.size} takes) =="
    init_paths = takes.transform_values { |t| init_path(t) }
    trees = init_paths.map { |label, path| { label: label, path: path, map: leaf_map(File.binread(path)) } }
    base = trees.first
    puts "base: #{base[:label]} → #{File.basename(File.dirname(File.dirname(base[:path])))}/masters/init.mp4"
    all_paths = trees.flat_map { |t| t[:map].keys }.uniq.sort
    puts "box paths: #{all_paths.join(', ')}"

    raw_diffs = {}
    norm_diffs = {}
    trees.each_with_index do |t, _i|
      next if t.equal?(base)
      all_paths.each do |p|
        a = base[:map][p]
        b = t[:map][p]
        next if a == b
        raw_diffs[p] = true
        # udta/meta/ilst is iTunes-style user metadata (encoder/title tags
        # copied from the source master) — not decoder config. Diff it for
        # the record, but it cannot affect a single-init playlist.
        next if p.start_with?("moov/udta")
        norm_diffs[p] = true if normalize(p.split("/").last, a) != normalize(p.split("/").last, b)
      end
    end
    puts "raw-differing paths: #{raw_diffs.keys.sort.join(', ')}"
    puts "decoder-relevant differing paths: #{norm_diffs.keys.sort.join(', ')}"
    if raw_diffs.any? { |p, _| p.start_with?("moov/udta") }
      a = base[:map]["moov/udta/meta"].to_s
      other = (trees.find { |t| !t.equal?(base) && t[:map]["moov/udta/meta"] != a } || trees[1])[:map]["moov/udta/meta"].to_s
      puts "udta/meta (metadata only, ignored): base …#{a[-32, 32].unpack('H*').first[48, 16]} vs other …#{other[-32, 32].unpack('H*').first[48, 16]}"
    end

    if norm_diffs.empty?
      puts "SEMANTIC_INIT_COMPAT_OK — decoder-relevant boxes (stsd/ASC, timescales, trex, stbl) byte-identical;" \
           " diffs confined to moov/udta metadata"
    else
      puts "SEMANTIC_INIT_COMPAT_FAIL — structural differences:"
      norm_diffs.keys.sort.each do |p|
        other = trees.find { |t| !t.equal?(base) && normalize(p.split("/").last, t[:map][p]) != normalize(p.split("/").last, base[:map][p]) }
        b = other[:map][p]
        at = first_diff(base[:map][p], b)
        puts "  #{p} (#{other[:label]}):"
        puts "    base:  #{hex_at(base[:map][p], at)}"
        puts "    other: #{hex_at(b, at)}"
      end
    end

    puts
    puts "== B) fragment decode-timeline probe (tfdt) =="
    restarts = 0
    takes.sort_by { |(key, pos), _| [key, pos] }.each do |(key, pos), take|
      segs = Triptych::Segment.where(take_id: take.id).ready.order(:sequence)
      first_path = segment_file(take, segs.first&.sequence)
      last_path = segment_file(take, segs.last&.sequence)
      if first_path.nil? || !File.exist?(first_path)
        puts "#{key}/track#{pos} take#{take.id}: no segments on disk (#{segs.size} rows)"
        next
      end
      f_first = tfdt(File.binread(first_path))
      f_last = last_path && File.exist?(last_path) ? tfdt(File.binread(last_path)) : nil
      scale = 48_000.0
      puts "#{key}/track#{pos} take#{take.id}: #{segs.size} segs — first tfdt=#{f_first ? (f_first / scale).round(3) : '?'}s" \
           "#{f_last ? " last tfdt=#{(f_last / scale).round(3)}s" : ''} (#{File.basename(last_path || first_path)})"
      restarts += 1 if f_first && f_first < scale
    end
    if restarts.positive?
      puts "FRAGMENT_TIMELINE_COLLIDES — per-take timelines restart near 0; a flat concat without " \
           "#EXT-X-DISCONTINUITY appends non-monotonic decode times at every track boundary (MSE rejects)."
    else
      puts "FRAGMENT_TIMELINE_CONTINUOUS — decode times never restart; flat concat is timeline-safe."
    end
  end

  # ── MP4 box parsing ──

  def self.parse_boxes(data, from, to)
    boxes = []
    pos = from
    while pos + 8 <= to
      size = data[pos, 4].unpack1("N")
      type = data[pos + 4, 4]
      header = 8
      if size == 0
        size = to - pos
      elsif size == 1
        size = data[pos + 8, 8].unpack1("Q>")
        header = 16
      end
      break if size < header || pos + size > to
      boxes << { type: type, payload: data[pos + header, size - header] }
      pos += size
    end
    boxes
  end

  def self.walk(data, prefix, map)
    parse_boxes(data, 0, data.bytesize).each do |box|
      path = prefix.empty? ? box[:type] : "#{prefix}/#{box[:type]}"
      if CONTAINERS.include?(box[:type])
        walk(box[:payload], path, map)
      else
        map[path] = box[:payload]
      end
    end
    map
  end

  def self.leaf_map(data)
    walk(data, "", {})
  end

  def self.normalize(type, payload)
    p = payload.dup
    version = p.getbyte(0)
    case type
    when "mvhd", "tkhd", "mdhd"
      if version == 1 && p.bytesize >= 36
        p[4, 8] = ("\0" * 8); p[12, 8] = ("\0" * 8)
        p[dur_offset_v1(type), 8] = ("\0" * 8)
      elsif p.bytesize >= 24
        p[4, 4] = ("\0" * 4); p[8, 4] = ("\0" * 4)
        p[dur_offset_v0(type), 4] = ("\0" * 4)
      end
    when "mehd"
      if version == 1 && p.bytesize >= 12
        p[4, 8] = ("\0" * 8)
      elsif p.bytesize >= 8
        p[4, 4] = ("\0" * 4)
      end
    end
    p
  end

  def self.dur_offset_v0(type)
    { "mvhd" => 16, "tkhd" => 20, "mdhd" => 16 }.fetch(type)
  end

  def self.dur_offset_v1(type)
    { "mvhd" => 24, "tkhd" => 28, "mdhd" => 24 }.fetch(type)
  end

  # First baseMediaDecodeTime in the file's first moof (tfdt, 48kHz timescale).
  def self.tfdt(data)
    parse_boxes(data, 0, data.bytesize).each do |box|
      next unless box[:type] == "moof"
      val = walk_tfdt(box[:payload])
      return val if val
    end
    nil
  end

  def self.walk_tfdt(data)
    parse_boxes(data, 0, data.bytesize).each do |box|
      next unless box[:type] == "traf"
      parse_boxes(box[:payload], 0, box[:payload].bytesize).each do |child|
        next unless child[:type] == "tfdt"
        payload = child[:payload]
        version = payload.getbyte(0)
        return version == 1 ? payload[4, 8].unpack1("Q>") : payload[4, 4].unpack1("N")
      end
    end
    nil
  end

  def self.init_path(take)
    Triptych::Render::Segmenter.new(take: take, mode: :masters).init_segment_path
  end

  def self.segment_file(take, sequence)
    return nil unless sequence
    path = Triptych::Render::Segmenter.new(take: take, mode: :masters).segment_path(sequence)
    File.exist?(path) ? path : nil
  end

  def self.first_diff(a, b)
    (0...[a.bytesize, b.bytesize].min).each { |i| return i if a.getbyte(i) != b.getbyte(i) }
    [a.bytesize, b.bytesize].min
  end

  def self.hex_at(str, at)
    from = [at - 6, 0].max
    str[from, 16].unpack("H*").first.scan(/../).join(" ") + "  (@#{at})"
  end
end

InitCompare.run
