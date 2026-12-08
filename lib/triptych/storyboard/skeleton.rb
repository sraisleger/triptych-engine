# frozen_string_literal: true

module Triptych
  module Storyboard
    # Creates draft Frames from measured song structure. This is deliberately
    # conservative: it never retires approved frames, and without `replace: true`
    # it leaves an already-populated scene untouched.
    class Skeleton
      MIN_SECTION_MS = 8_000
      FALLBACK_PARTS = 4

      attr_reader :scene, :item, :replace, :timing

      def initialize(scene:, item:, replace: false, timing: nil)
        @scene = scene
        @item = item
        @replace = replace
        @timing = timing || TimingSource.for_item(item)
      end

      def call
        return result(skipped: true, reason: "scene already has frames") if scene.frames.any? && !replace

        retire_replaceable_frames! if replace
        ranges = structural_ranges
        created = ranges.each_with_index.map do |range, idx|
          create_frame(range, idx)
        end
        result(skipped: false, created: created.size, frames: created, quality: timing.quality)
      end

      def self.call(**kwargs)
        new(**kwargs).call
      end

      private

      def structural_ranges
        measured = timing.sections.map do |section|
          {
            in_ms: section["start_ms"],
            out_ms: section["end_ms"],
            label: section["label"],
            kind: section["kind"],
            snap: { "type" => "section", "ordinal" => section["ordinal"], "quality" => timing.quality }
          }
        end
        measured = merge_short_ranges(measured)
        return measured if measured.any?

        fallback_ranges
      end

def merge_short_ranges(ranges)
  return [] if ranges.empty?

  merged = []
  ranges.each do |range|
    if merged.empty?
      merged << range.dup
      next
    end

    previous = merged.last
    previous_short = (previous[:out_ms] - previous[:in_ms]) < MIN_SECTION_MS
    current_short = (range[:out_ms] - range[:in_ms]) < MIN_SECTION_MS

    if previous_short || current_short
      previous[:out_ms] = range[:out_ms]
      previous[:label] = [previous[:label], range[:label]].compact.uniq.join(" / ")
      previous[:snap] = previous[:snap].merge("merged" => true)
    else
      merged << range.dup
    end
  end
  merged
end

def fallback_ranges

        duration = timing.duration_ms.to_i
        return [] unless duration.positive?

        step = (duration.to_f / FALLBACK_PARTS).round
        FALLBACK_PARTS.times.map do |idx|
          in_ms = idx * step
          out_ms = idx == FALLBACK_PARTS - 1 ? duration : ((idx + 1) * step)
          {
            in_ms:,
            out_ms:,
            label: "Part #{idx + 1}",
            kind: "estimated",
            snap: { "type" => "even_split", "ordinal" => idx, "quality" => "estimated" }
          }
        end
      end

      def retire_replaceable_frames!
        scene.frames.each do |frame|
          next unless frame.status == "draft"
          frame.update!(status: "retired")
        end
      end

      def create_frame(range, idx)
        frame = Frame.new(parent_id: scene.id)
        frame.name = range[:label].presence || "Frame #{idx + 1}"
        frame.frmt = "still"
        frame.status = "draft"
        frame.seq = next_seq + idx
        frame.in_ms = range[:in_ms]
        frame.out_ms = range[:out_ms]
        frame.transition = scene.transition.presence || "cut"
        frame.motion = scene.motion_note.presence || "still"
        frame.caption = idx.zero? ? scene.intertitle : nil
        frame.snap = range[:snap]
        frame.save!

        plate = Plate.new(parent_id: frame.id)
        plate.name = "Held frame"
        plate.frmt = "stub"
        plate.status = "ready"
        plate.prompt = scene.motif
        plate.aspect = scene.board&.aspect || "9:16"
        plate.lyric_influence = scene.effective_lyric_influence
        plate.save!
        frame.update!(active_plate_id: plate.id)
        frame
      end

      def next_seq
        (Frame.active.where(parent_id: scene.id).maximum(:seq) || 0) + 1
      end

      def result(skipped:, created: 0, frames: [], quality: timing.quality, reason: nil)
        {
          skipped:,
          reason:,
          created:,
          frames:,
          quality:,
          warnings: timing.warnings
        }
      end
    end
  end
end
