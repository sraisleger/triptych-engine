module Triptych
  module Cuts
    class Recorder
      HOLD_THRESHOLD = 8.0  # seconds past a seam = hold
      BAIL_THRESHOLD = 8.0  # splice away within 8s = bail

      attr_reader :session, :cut, :results

      def initialize(session:)
        @session = session
        @cut = nil
        @results = { events: 0, feedback: 0 }
      end

      def call
        ensure_cut
        self
      end

      def record_segment(take:, section_position:, cut_time:)
        ensure_cut
        position = next_position

        cut.cut_events.create!(
          position: position,
          kind: "segment",
          take_id: take.id,
          section_position: section_position,
          cut_time: cut_time,
          source_in: cut_time
        )
        @results[:events] += 1
      end

      def record_seam(seam:, take:, cut_time:, section_position: nil)
        ensure_cut
        
        detect_bail(cut_time)
        
        position = next_position

        cut.cut_events.create!(
          position: position,
          kind: "seam",
          seam_id: seam.id,
          take_id: take.id,
          section_position: section_position,
          cut_time: cut_time,
          source_in: cut_time
        )
        @results[:events] += 1
      end

      def record_feedback(seam:, action:, at_time:)
        ensure_cut
        position = next_position

        cut.cut_events.create!(
          position: position,
          kind: "feedback",
          seam_id: seam.id,
          cut_time: at_time,
          payload: { action: action }
        )

        # Update seam implicit feedback counters
        case action.to_s
        when "hold"
          seam.increment!(:held)
        when "bail"
          seam.increment!(:bailed)
        end

        seam.increment!(:plays)
        @results[:feedback] += 1
      end

      # Derive implicit feedback from playhead position relative to last seam
      def evaluate_implicit_feedback(current_time, last_seam_event)
        return unless last_seam_event

        seam = last_seam_event.seam
        return unless seam

        elapsed = current_time - (last_seam_event.cut_time || 0)

        if elapsed > HOLD_THRESHOLD
          # Listener stayed past the seam — hold
          record_feedback(seam: seam, action: "hold", at_time: current_time)
          true
        end
      end

      def edl
        return [] unless cut
        cut.cut_events.ordered.map do |e|
          {
            position: e.position,
            kind: e.kind,
            take_id: e.take_id,
            seam_id: e.seam_id,
            section_position: e.section_position,
            cut_time: e.cut_time,
            payload: e.payload
          }
        end
      end

      def finalize!
        return unless cut
        duration = compute_duration
        cut.update!(
          duration_seconds: duration,
          seam_count: cut.cut_events.where(kind: "seam").count,
          edl: edl
        )
        cut
      end

      private

      def detect_bail(current_time)
        last_seam = cut.cut_events.where(kind: "seam").order(:position).last
        return unless last_seam && last_seam.seam

        elapsed = current_time - (last_seam.cut_time || 0)
        if elapsed > 0 && elapsed < BAIL_THRESHOLD
          record_feedback(seam: last_seam.seam, action: "bail", at_time: current_time)
        end
      end

      def ensure_cut
        @cut ||= session.cuts.first_or_create!(slug: "session-#{session.id}-#{Time.current.to_i}")
      end

      def next_position
        cut.cut_events.maximum(:position).to_i + 1
      end

      def compute_duration
        events = cut.cut_events.ordered.to_a
        return 0 if events.empty?
        last = events.last
        first = events.first
        (last.cut_time || 0) - (first.cut_time || 0)
      end
    end
  end
end
