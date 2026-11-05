module Triptych
  module Splice
    class Scheduler
      LOOKAHEAD_SEGMENTS = 3
      SEGMENT_TARGET = 6.0

      attr_reader :session, :seam, :quantize, :result

      def initialize(session:, seam: nil, quantize: "section")
        @session = session
        @seam = seam
        @quantize = quantize
        @result = nil
      end

      def call
        target = resolve_target
        return { error: "no valid splice point found" } unless target

        arm_splice(target)
        enqueue_bridge
        enqueue_repump(target)

        @result = {
          target_segment: target[:segment],
          target_time: target[:time],
          eta_seconds: target[:eta],
          seam_id: seam.id,
          armed: true
        }
      end

      def cancel
        # Revert to pre-splice state: restore previous take and pop splice_log
        log = session.splice_log || []
        if log.any?
          last = log.last
          prev_take_id = last["from_take_id"]
          log.pop
          session.update!(
            current_take_id: prev_take_id,
            current_section_position: nil,
            splice_log: log
          )
        else
          session.update!(current_section_position: nil) if session.current_section_position.present?
        end
        { cancelled: true, seam_id: seam.id }
      end

      private

      def resolve_target
        playhead = session.current_section_position || 0
        take = session.current_take
        return nil unless take

        sections = take.sections.ordered.to_a
        return nil if sections.empty?

        # Find the next boundary based on quantize mode
        case quantize
        when "section"
          find_next_section_boundary(sections, playhead)
        when "bar"
          find_next_bar_boundary(take, playhead)
        when "beat"
          find_next_beat_boundary(take, playhead)
        when "immediate"
          find_next_segment_boundary(take, playhead)
        else
          find_next_section_boundary(sections, playhead)
        end
      end

      def find_next_section_boundary(sections, playhead)
        # Find next section start after playhead
        target_section = sections.find { |s| s.start_time > playhead + 1.0 }
        return nil unless target_section

        target_time = target_section.start_time
        segment_index = (target_time / SEGMENT_TARGET).floor

        {
          time: target_time,
          segment: segment_index,
          eta: target_time - playhead,
          section: target_section
        }
      end

      def find_next_bar_boundary(take, playhead)
        beat_times = extract_beat_times(take)
        return find_next_section_boundary(take.sections.ordered.to_a, playhead) if beat_times.empty?

        bar_every = take.beats_per_bar || 4

        # Every 4 beats = 1 bar
        bar_starts = beat_times.each_slice(bar_every).map(&:first)
        target = bar_starts.find { |b| b > playhead + 0.5 }
        return nil unless target

        segment_index = (target / SEGMENT_TARGET).floor
        { time: target, segment: segment_index, eta: target - playhead }
      end

      def find_next_beat_boundary(take, playhead)
        beat_times = extract_beat_times(take)
        target = beat_times.find { |b| b > playhead + 0.2 }
        return nil unless target

        segment_index = (target / SEGMENT_TARGET).floor
        { time: target, segment: segment_index, eta: target - playhead }
      end

      def find_next_segment_boundary(take, playhead)
        target = ((playhead / SEGMENT_TARGET).floor + 1) * SEGMENT_TARGET
        segment_index = (target / SEGMENT_TARGET).floor
        { time: target, segment: segment_index, eta: target - playhead }
      end

      def arm_splice(target)
        # Record the armed splice as a cut event
        session.cuts.create!(slug: "session-#{session.id}-#{Time.current.to_i}") unless session.cuts.any?

        cut = session.cuts.first
        cut.cut_events.create!(
          position: cut.cut_events.maximum(:position).to_i + 1,
          kind: "seam",
          seam_id: seam.id,
          take_id: seam.to_section.take_id,
          section_position: seam.to_section.position,
          cut_time: target[:time]
        )

        # Record splice in session splice_log and switch current_take
        new_take = seam.to_section.take
        log = session.splice_log || []
        log << {
          from_take_id: session.current_take_id,
          to_take_id: new_take.id,
          splice_time: target[:time],
          segment_index: target[:segment],
          seam_id: seam.id,
          spliced_at: Time.current.iso8601
        }

        session.update!(
          current_take_id: new_take.id,
          current_section_position: target[:segment],
          splice_log: log
        )
      end

      def enqueue_bridge
        # Enqueue bridge rendering (async) if not already rendered
        unless seam.bridge_path && File.exist?(seam.bridge_path)
          Triptych::BridgeRenderJob.perform_later(seam.id)
        end
      end

      def enqueue_repump(target)
        # Enqueue segment pump for the new take after splice point
        Triptych::SegmentPumpJob.perform_later(session.id, target[:segment])
      end

      def extract_beat_times(take)
        return [] unless take.transient_map_path && File.exist?(take.transient_map_path)
        data = JSON.parse(File.read(take.transient_map_path))
        data["beat_times"] || []
      rescue
        []
      end

      class << self
        def schedule(session:, seam:, quantize: "section")
          new(session:, seam:, quantize:).call
        end
      end
    end
  end
end
