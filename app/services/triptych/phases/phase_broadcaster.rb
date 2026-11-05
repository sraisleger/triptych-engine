module Triptych
  module Phases
    class PhaseBroadcaster
      attr_reader :session

      def initialize(session:)
        @session = session
        @last_phase = nil
      end

      def broadcast_if_changed
        current = Triptych::Phases::SessionPhase.new(session: session).current_phase
        return if current == @last_phase
        old = @last_phase
        @last_phase = current

        take = session.current_take
        section = current_section(take)

        payload = {
          type: "phase_change",
          phase: current,
          old_phase: old,
          section: section_data(section),
          take: take_data(take),
          timestamp: Time.current.iso8601
        }

        # Broadcast on the session channel (for Turbo Stream consumers)
        Triptych::SessionChannel.broadcast_to(session, payload)

        # Also broadcast on the WR-facing channel (spec §9.3)
        ActionCable.server.broadcast("writers_room:triptych:phase_changes", payload)

        payload
      end

      private

      def current_section(take)
        return nil unless take
        pos = session.current_section_position || 0
        take.sections.ordered.where(position: pos).first || take.sections.ordered.first
      end

      def section_data(section)
        return {} unless section
        {
          kind: section.kind,
          energy: section.energy,
          vocal_present: section.vocal_present
        }
      end

      def take_data(take)
        return {} unless take
        {
          work_title: take.work&.title,
          style_cohort: take.style_cohort&.name,
          bpm: take.bpm
        }
      end

      class << self
        def broadcast(session)
          new(session: session).broadcast_if_changed
        end
      end
    end
  end
end
