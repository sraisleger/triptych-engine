require_relative "../test_helper"

class InteractionLifecycleTest < Minitest::Test
  class ExplodingDimension
    def handle_interaction_phase(phase, type)
      raise StandardError, "Boom dynamically!" if phase == :production
      :ok
    end
  end

  class FakeParticipant
    def id; "agent_99"; end
    def profile
      OpenStruct.new(dimensions: { exploder: ExplodingDimension.new })
    end
  end

  def setup
    @participant = FakeParticipant.new
    @lifecycle = Subtext::Interactions::InteractionLifecycle.new("ix_123", [@participant], :test_interaction)
    @recorded_messages = []
    
    LocalBus.subscribe("subtext.events.interaction_phase_changed") do |msg|
      @recorded_messages << msg
    end
  end

  def test_lifecycle_aborts_on_fatal_phase_errors
    @lifecycle.execute
    
    # It hits :setup and :preparation successfully, then fails in :production
    assert_equal 2, @recorded_messages.size
    
    phases_run = @recorded_messages.map { |m| m.data[:phase] }
    assert_equal [:setup, :preparation], phases_run
    
    # Event store append might not have happened if we mock it, wait test_helper EventStore is just empty
  end
end
