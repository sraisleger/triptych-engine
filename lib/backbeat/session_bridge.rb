module Backbeat
  # SessionBridge wires the Backbeat musical runtime into a Triptych session.
  #
  # It creates a Subtext workspace with musical dimensions, registers a
  # MusicalClock, and provides hooks for the BeaconsController to fire
  # section-change ticks. The bridge is the single integration point
  # between Triptych's playback lifecycle and Backbeat's behavioral state.
  #
  class SessionBridge
    attr_reader :session, :workspace, :agent

    def initialize(session)
      @session = session
      @workspace = Subtext::Workspace.new(:"triptych_session_#{session.id}")
      @agent = Subtext::Agent.new(id: "listener_#{session.id}", workspace: workspace)
      setup_agent_dimensions
      register_representations
    end

    # Fire a section-change tick from a beacon callback.
    # Called when BeaconsController detects a section boundary crossing.
    def on_section_change(section:, take:)
      Backbeat.ensure_musical_clock!
      clock = Backbeat.musical_clock
      clock.start! unless clock.running?
      clock.tick_section!(session: session, section: section, take: take)

      # Update listener representation
      listener = agent >> :listener
      listener.record_section!
    end

    # Fire a beat-level tick for finer-grained musical awareness.
    def on_beat(take:, playhead:)
      Backbeat.ensure_musical_clock!
      clock = Backbeat.musical_clock
      return unless clock.running?
      clock.tick_beat!(session: session, take: take, playhead: playhead)
    end

    # Record a splice event in the listener representation.
    def on_splice(seam:)
      listener = agent >> :listener
      listener.record_splice!
      listener.record_feedback(:splice, :medium)
    end

    # Get the performance representation for decision-making.
    def performance
      agent >> :performance
    end

    # Get the listener representation for engagement tracking.
    def listener
      agent >> :listener
    end

    # Get the curator representation for take/seam recommendations.
    def curator
      agent >> :curator
    end

    # Current musical state snapshot — all dimensions combined.
    def musical_state
      agent.profile_state
    end

    # Should we suggest a splice based on current musical state?
    def should_suggest_splice?
      performance.should_splice?
    end

    # Should we suggest a deepen transition?
    def should_suggest_deepen?
      performance.should_deepen?
    end

    # Should we suggest a wild transition?
    def should_suggest_wild?
      performance.should_wild?
    end

    # Evaluate a seam for the current musical context.
    def evaluate_seam(seam)
      curator.evaluate_seam(seam: seam, musical_state: musical_state)
    end

    # Recommend a take from candidates given current musical state.
    def recommend_take(pool_query:, candidates:)
      curator.recommend_take(pool_query: pool_query, candidates: candidates, musical_state: musical_state)
    end

    # Should we finalize the session?
    def should_finalize?
      curator.should_finalise?(musical_state: musical_state)
    end

    # Clean up — stop the musical clock for this session.
    def shutdown
      # Clock is shared across sessions, don't stop it here.
      # Individual session cleanup is handled by dimension state going stale.
    end

    class << self
      # Get or create a bridge for a session.
      def for(session)
        @bridges ||= {}
        key = session.id
        @bridges[key] ||= new(session)
      end

      # Clear cached bridges (e.g. on server restart).
      def clear!
        @bridges = nil
      end
    end

    private

    def setup_agent_dimensions
      agent.profile.add_dimension(:tempo, Backbeat::Dimensions::TempoDimension, initial_bpm: session.current_take&.bpm)
      agent.profile.add_dimension(:section, Backbeat::Dimensions::SectionDimension)
      agent.profile.add_dimension(:energy, Backbeat::Dimensions::EnergyDimension)
      workspace.register_agent(agent)
    end

    def register_representations
      agent.class.represents_as :performance, Backbeat::Representations::Performance
      agent.class.represents_as :listener, Backbeat::Representations::Listener
      agent.class.represents_as :curator, Backbeat::Representations::Curator
    end
  end
end
