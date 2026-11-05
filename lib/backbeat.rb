return if defined?(Backbeat)

# Explicitly require Subtext files in dependency order (bypassing Zeitwerk
# to avoid conflicts with Rails' autoloader claiming the Subtext namespace).
require_relative "subtext/representations/contracts"
require_relative "subtext/representations/context_stack"
require_relative "subtext/representations/context_modifier"
require_relative "subtext/representations/base"
require_relative "subtext/representations/for_observer"
require_relative "subtext/representations/engine"
require_relative "subtext/representations/proxy"
require_relative "subtext/representations/observer_proxy"
require_relative "subtext/representations/group_context"
require_relative "subtext/representations/narrative"
require_relative "subtext/representations/research"
require_relative "subtext/representations/system_resource"
require_relative "subtext/representable"
require_relative "subtext/profile"
require_relative "subtext/agent"
require_relative "subtext/agents/automaton"
require_relative "subtext/agents/autonomous_agent"
require_relative "subtext/agents/simulation_agent"
require_relative "subtext/workspace"
require_relative "subtext/tick_bus"
require_relative "subtext/clocks/base_clock"
require_relative "subtext/clocks/system_clock"
require_relative "subtext/clocks/clock_registry"
require_relative "subtext/clocks/phase_clock"
require_relative "subtext/base_dimension"

require_relative "backbeat/musical_clock"
require_relative "backbeat/dimensions/tempo_dimension"
require_relative "backbeat/dimensions/section_dimension"
require_relative "backbeat/dimensions/energy_dimension"
require_relative "backbeat/representations/performance"
require_relative "backbeat/representations/listener"
require_relative "backbeat/representations/curator"
require_relative "backbeat/session_bridge"

module Backbeat
  VERSION = "0.1.0"

  class Error < StandardError; end

  class << self
    def boot!
      Subtext.boot! unless Subtext::Clocks::ClockRegistry.registered?(:musical)
      ensure_musical_clock!
      self
    end

    def ensure_musical_clock!
      return if Subtext::Clocks::ClockRegistry.registered?(:musical)
      Subtext::Clocks::ClockRegistry.register(:musical, Backbeat::MusicalClock.new)
    end

    def musical_clock
      Subtext::Clocks::ClockRegistry.resolve(:musical)
    end
  end
end
