# frozen_string_literal: true

module Triptych
  # StageSync — everything /trip/stage needs so the three album versions of a
  # song behave like one program on three stations.
  #
  # 1. SONG IDENTITY across albums (key_for): titles are normalized so
  #    "Meantime-1", "meantime-2" and "Meantime" are one song, and file-style
  #    titles ("long_and_dead_end_road") join their sheet-style twins.
  #
  # 2. POSITION MAP (build): every version of a song gets `anchors`, pairs of
  #    [this_version_ms, canonical_ms]. The canonical timeline is the
  #    reference version's (the one with the richest lyric alignment), so any
  #    version maps to any other through it: ms -> canonical -> ms. Anchors
  #    come from, in order of trust:
  #      lyrics       matched lyric lines (monotonic LCS on normalized text)
  #      sections     identical section-label sequences
  #      proportional start/end only (instrumentals, mismatched structures)
  #    Anything implausible (too few matches, runaway tempo ratio) falls
  #    through to the next method, so a bad alignment never beats the
  #    always-safe proportional map.
  #
  # 3. CREDITS ORDER (credits_last): item 0 of a preset album is the preview /
  #    closing-credits track — it is not played when the album starts, it
  #    plays in full after the last song.
  module StageSync
    MIN_LINE_ANCHORS = 3
    MIN_GAP_MS = 200
    SLOPE_RANGE = (0.4..2.5)
    FUZZY_JACCARD = 0.7
    LEAD_ARTICLE = /\A(the|a)-/

    module_function

    def key_for(item)
      title = item.effective_snapshot["title"].presence || File.basename(item.file_path.to_s, ".*")
      key_for_title(title)
    end

    def key_for_title(title)
      Triptych::Radio::SongKey.from_title(title).tr("_", "-").sub(LEAD_ARTICLE, "")
    end

    # entries: [[slot_key, [items]], ...]  ->  { item_id => { key:, method:, dur_ms:, anchors: [[ms, canon_ms]] } }
    def build(entries)
      rows = entries.flat_map do |slot_key, items|
        items.map do |item|
          timing = Triptych::Storyboard::TimingSource.for_item(item)
          { id: item.id, slot: slot_key, key: key_for(item), timing: timing, dur: duration_ms(item, timing) }
        end
      end

      rows.group_by { |r| r[:key] }.each_with_object({}) do |(_key, group), out|
        ref = group.max_by { |r| [r[:timing].lines.size, r[:dur].to_i] }
        group.each do |row|
          method, anchors = row.equal?(ref) ? ["reference", identity(row[:dur])] : align(ref, row)
          out[row[:id]] = { key: row[:key], method: method, dur_ms: row[:dur], anchors: anchors }
        end
      end
    end

    # Broadcast order for a preset album: the preview song (lane item 0) plays
    # LAST, after the closing "after" break of the final song, and takes with
    # it any break anchored directly before it.
    def credits_last(slots)
      idx = slots.index { |s| s[:kind] == "item" && s[:seq].to_i.zero? }
      return slots unless idx && slots.count { |s| s[:kind] == "item" } > 1

      preview = slots[idx].merge(preview: true)
      lead = slots[0...idx]
      pulled = lead.last && lead.last[:kind] == "break" && lead.last[:song_key] == preview[:song_key] ? [lead.pop] : []
      lead + slots[(idx + 1)..] + pulled + [preview]
    end

    # ── alignment ────────────────────────────────────────────────────────────

    def align(ref, row)
      anchors = line_anchors(ref[:timing], row[:timing])
      return ["lyrics", cap(anchors, ref, row)] if anchors

      anchors = section_anchors(ref[:timing], row[:timing])
      return ["sections", cap(anchors, ref, row)] if anchors

      ["proportional", cap([], ref, row)]
    end

    def identity(dur)
      dur.to_i.positive? ? [[0, 0], [dur, dur]] : [[0, 0]]
    end

    def line_anchors(ref, other)
      return nil if ref.lines.empty? || other.lines.empty?

      pairs = lcs(ref.lines, other.lines)
      points = pairs.flat_map do |a, b|
        pts = [[b["start_ms"], a["start_ms"]]]
        pts << [b["end_ms"], a["end_ms"]] if b["end_ms"] - b["start_ms"] > 400 && a["end_ms"] - a["start_ms"] > 400
        pts
      end
      points = monotonic(points)
      pairs.size >= MIN_LINE_ANCHORS && points.size >= MIN_LINE_ANCHORS && plausible?(points) ? points : nil
    end

    def section_anchors(ref, other)
      labels = ->(t) { t.sections.map { |s| s["label"].to_s.downcase.strip } }
      return nil if ref.sections.size < 2 || labels.(ref) != labels.(other)

      points = monotonic(ref.sections.zip(other.sections).map { |a, b| [b["start_ms"], a["start_ms"]] })
      points.size >= 2 && plausible?(points) ? points : nil
    end

    # ms in the other version -> ms in the reference; keep strictly increasing
    # on both axes so the map is invertible.
    def monotonic(points)
      points.sort_by(&:first).each_with_object([]) do |(b, a), out|
        next if out.any? && (b - out.last[0] < MIN_GAP_MS || a - out.last[1] < MIN_GAP_MS)

        out << [b, a]
      end
    end

    def plausible?(points)
      return false if points.size < 2

      span_b = points.last[0] - points.first[0]
      span_a = points.last[1] - points.first[1]
      span_b.positive? && SLOPE_RANGE.cover?(span_a.to_f / span_b)
    end

    # pin both ends so positions before the first / after the last matched
    # point scale instead of extrapolating
    def cap(points, ref, row)
      pts = points.dup
      pts.unshift([0, 0]) if pts.empty? || (pts.first[0].positive? && pts.first[1].positive?)
      tail = [row[:dur].to_i, ref[:dur].to_i]
      pts << tail if tail.all?(&:positive?) && (pts.empty? || (tail[0] > pts.last[0] + MIN_GAP_MS && tail[1] > pts.last[1] + MIN_GAP_MS))
      pts
    end

    # Longest common subsequence over lines compared by normalized text.
    # Returns matched [ref_line, other_line] pairs in order.
    def lcs(ref_lines, other_lines)
      a = ref_lines.map { |l| tokens(l["text"]) }
      b = other_lines.map { |l| tokens(l["text"]) }
      n = a.size
      m = b.size
      table = Array.new(n + 1) { Array.new(m + 1, 0) }
      (1..n).each do |i|
        (1..m).each do |j|
          table[i][j] = similar?(a[i - 1], b[j - 1]) ? table[i - 1][j - 1] + 1 : [table[i - 1][j], table[i][j - 1]].max
        end
      end
      pairs = []
      i = n
      j = m
      while i.positive? && j.positive?
        if similar?(a[i - 1], b[j - 1]) && table[i][j] == table[i - 1][j - 1] + 1
          pairs.unshift([ref_lines[i - 1], other_lines[j - 1]])
          i -= 1
          j -= 1
        elsif table[i - 1][j] >= table[i][j - 1]
          i -= 1
        else
          j -= 1
        end
      end
      pairs
    end

    def tokens(text) = text.to_s.downcase.gsub(/[^\p{Alnum}\s]/, "").split

    def similar?(x, y)
      return false if x.empty? || y.empty?
      return true if x == y
      return false if x.size < 3 || y.size < 3

      (x & y).size.to_f / (x | y).size >= FUZZY_JACCARD
    end

    def duration_ms(item, timing)
      return timing.duration_ms if timing.duration_ms.to_i.positive?

      (item.effective_snapshot["duration_sec"] || item.effective_snapshot["duration"]).to_f.*(1000).round
    end
  end
end
