module Triptych
  module Phases
    class SessionPhase
      # Maps section kinds to phases (reuses SectionPhaseMapper mapping from spec §12.6)
      SECTION_TO_PHASE = {
        "intro" => :opening,
        "verse" => :rising_action,
        "chorus" => :midpoint,
        "bridge" => :falling_action,
        "instrumental" => :rising_action,
        "outro" => :resolution
      }.freeze

      # Phase → slot weight biases (from AxisMapper::PHASE_CONSTRAINTS)
      PHASE_SLOT_WEIGHTS = {
        opening:         { deepen: 1.5, shift: 1.2, change: 0.8, wild: 0.3 },
        rising_action:   { deepen: 1.0, shift: 1.0, change: 1.5, wild: 0.8 },
        midpoint:        { deepen: 0.8, shift: 1.0, change: 1.0, wild: 2.0 },
        climax:          { deepen: 0.6, shift: 1.0, change: 1.2, wild: 1.0 },
        resolution:      { deepen: 1.2, shift: 1.0, change: 0.6, wild: 0.4 }
      }.freeze

      # Default session duration estimate (30 min)
      DEFAULT_SESSION_DURATION = 1800

      attr_reader :session, :spread

      def initialize(session:)
        @session = session
        @spread = session.spread
      end

      def current_phase
        return section_based_phase unless spread && spread.phases.any?

        # Time-based progression against spread's phase count
        elapsed = elapsed_seconds
        phases = spread.phases.map(&:to_sym)
        total = estimated_session_duration

        return phases.first if total.zero?

        index = (elapsed.to_f / total * phases.size).to_i
        index = [index, phases.size - 1].min
        phases[index]
      end

      def slot_weights
        phase = current_phase
        PHASE_SLOT_WEIGHTS[phase] || { deepen: 1.0, shift: 1.0, change: 1.0, wild: 1.0 }
      end

      def phase_query
        return {} unless spread

        # Get the pool_query from the spread
        pool_query = spread.pool_query || {}
        return pool_query unless pool_query.is_a?(Hash)

        # Merge with phase-specific constraints
        phase = current_phase
        card = spread.card_for_phase(phase)
        if card && card.phase_query.present?
          card.phase_query
        else
          pool_query
        end
      end

      def elapsed_seconds
        return 0 unless session.cuts.any?
        cut = session.cuts.first
        events = cut.cut_events.ordered.to_a
        return 0 if events.empty?
        first = events.first
        last = events.last
        (last.cut_time || 0) - (first.cut_time || 0)
      end

      def advance_phase!
        # Phase advance is derived from elapsed time and spread phases.
        # This method is a no-op stub — phase progression happens automatically
        # via current_phase which computes from elapsed_seconds.
        # Manual phase override should use session.update! directly.
        current_phase
      end

      private

      def section_based_phase
        # Fallback when no spread: derive phase from current section kind
        take = session.current_take
        return :opening unless take

        pos = session.current_section_position || 0
        section = take.sections.ordered.where(position: pos).first || take.sections.ordered.first
        return :opening unless section

        SECTION_TO_PHASE[section.kind] || :opening
      end

      PHASE_DURATION_ESTIMATE = 360  # 6 minutes per phase

      def estimated_session_duration
        return DEFAULT_SESSION_DURATION unless spread
        phases = spread.phases
        return DEFAULT_SESSION_DURATION if phases.empty?
        phases.size * PHASE_DURATION_ESTIMATE
      end
    end
  end
end
