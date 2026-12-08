# frozen_string_literal: true

module Triptych
  module Storyboard
    # Splits one Frame into two at a song-relative millisecond position. The
    # first frame keeps its plate stack; the second receives copies of the
    # plate records (sharing the same files) so either half can diverge
    # independently afterwards.
    class FrameSplitter
      def initialize(frame:, at_ms:)
        @frame = frame
        @at_ms = at_ms.to_i
      end

      def call
        validate!
        second = build_second_half
        copy_plates_to(second)
        @frame.update!(out_ms: @at_ms)
        second.update!(active_plate_id: second.plates.first&.id) if second.plates.any?
        { first: @frame, second: }
      end

      def self.call(**kwargs)
        new(**kwargs).call
      end

      private

      def validate!
        raise ArgumentError, "frame has no timing" if @frame.in_ms.nil? || @frame.out_ms.nil?
        unless @at_ms > @frame.in_ms.to_i && @at_ms < @frame.out_ms.to_i
          raise ArgumentError, "split point must be inside frame range"
        end
      end

      def build_second_half
        sibling_max = Frame.active.where(parent_id: @frame.parent_id).maximum(:seq) || 0
        second = Frame.new(parent_id: @frame.parent_id)
        second.name = "#{@frame.name} (2)"
        second.frmt = @frame.frmt
        second.status = "draft" # splits always require re-approval of the new span
        second.seq = sibling_max + 1
        second.in_ms = @at_ms
        second.out_ms = @frame.out_ms
        second.transition = @frame.transition
        second.motion = @frame.motion
        second.caption = nil
        second.snap = @frame.snap
        second.save!
        second
      end

      def copy_plates_to(second)
        @frame.plates.each do |plate|
          copy = Plate.new(parent_id: second.id)
          copy.name = plate.name
          copy.frmt = plate.frmt
          copy.status = plate.status
          copy.file_path = plate.file_path
          copy.thumb_path = plate.thumb_path
          copy.prompt = plate.prompt
          copy.model = plate.model
          copy.seed = plate.seed
          copy.aspect = plate.aspect
          copy.lyric_influence = plate.lyric_influence
          copy.lyric_lines_used = plate.lyric_lines_used
          copy.derived_from_plate_id = plate.id
          copy.save!
        end
      end
    end
  end
end
