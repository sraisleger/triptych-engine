require "minitest/autorun"
require "ostruct"
require "securerandom"
require "pathname"
require "tmpdir"
require "active_support/all"
require "reg"
require "rez"

unless defined?(Guise::Actor)
  module Guise
    module Concerns
      module Behavioral
        def acting_as(role_mod)
          before = singleton_methods
          extend(role_mod)
          yield
        ensure
          added = singleton_methods - before
          added.each do |method_name|
            next unless singleton_methods.include?(method_name)
            singleton_class.send(:remove_method, method_name)
          rescue NameError
            singleton_class.send(:undef_method, method_name)
          end
        end
      end
    end

    class Actor
      include Guise::Concerns::Behavioral
      def initialize(**_opts); end
    end
  end
end

unless defined?(Vent::event_bus)
  module Vent
    class << self
      attr_accessor :event_bus
    end
  end
end

unless defined?(LocalBus::Message)
  module LocalBus
    module_function

    Message = Struct.new(:topic, :data)

    def subscriptions
      @subscriptions ||= Hash.new { |h, k| h[k] = [] }
    end

    def publish(topic_or_message, data = {})
      message = if topic_or_message.is_a?(Message)
        topic_or_message
      else
        Message.new(topic_or_message, data)
      end

      subscriptions[message.topic].dup.each { |handler| handler.call(message) }
      message
    end

    def subscribe(topic, &block)
      subscriptions[topic] << block
      block
    end

    def unsubscribe(subscription)
      subscriptions.each_value { |handlers| handlers.delete(subscription) }
    end

    def reset!
      @subscriptions = Hash.new { |h, k| h[k] = [] }
    end
  end
end

module Subtext

  class << self
    def configure
      yield self if block_given?
    end

    def deadline_pressure(level)       = Representations::ContextModifier.new(:deadline_pressure, level)
    def emotional_state(em, int = :med) = Representations::ContextModifier.new(:emotional_state, int, emotion: em)
    def focus_mode(type = :deep)        = Representations::ContextModifier.new(:focus, :high, mode: type)
    def collaboration_style(style)      = Representations::ContextModifier.new(:collaboration, :medium, style: style)

    def boot!
      Rez.register_handler("subtext", Subtext::Routing::LocationHandler)
      Subtext::Clocks::ClockRegistry.ensure_defaults!
      Subtext::Engines::TickHandler.subscribe!
      Subtext::Adapters::GuiseVentAdapter.install!
      Subtext::I18n::LocationLoader.load!(reload: true, strict: false)
      self
    end

    def version = Subtext::VERSION
  end

  module Engines
    module CollectiveEnvironment
      module_function

      def register_workspace(_workspace); end
    end
  end

  module Clocks
    class ClockRegistry
      class << self
        def instance
          @instance ||= new
        end

        def resolve(_name)
          nil
        end

        def registered?(name)
          instance.registered?(name)
        end

        def ensure_defaults!
          return if registered?(:system)
          register(:system, SystemClock.new(name: :system, interval: 1.0))
        end

        def register(name, clock)
          instance.register(name, clock)
        end
      end

      def initialize
        @store = {}
      end

      def register(name, clock)
        @store[name.to_sym] = clock
      end

      def registered?(name)
        @store.key?(name.to_sym)
      end

      def clear
        @store.clear
      end
    end
  end

  module Events
    module EventStore
      module_function

      def append(*); end
      def stream_for(_id); []; end
    end
  end
end

require_relative "../../lib/subtext/representations/contracts"
require_relative "../../lib/subtext/representations/context_stack"
require_relative "../../lib/subtext/representations/context_modifier"
require_relative "../../lib/subtext/representations/base"
require_relative "../../lib/subtext/representations/for_observer"
require_relative "../../lib/subtext/representations/engine"
require_relative "../../lib/subtext/representations/proxy"
require_relative "../../lib/subtext/representations/observer_proxy"
require_relative "../../lib/subtext/representations/group_context"
require_relative "../../lib/subtext/representations/narrative"
require_relative "../../lib/subtext/representations/research"
require_relative "../../lib/subtext/representations/system_resource"
require_relative "../../lib/subtext/representable"
require_relative "../../lib/subtext/profile"
require_relative "../../lib/subtext/agent"
require_relative "../../lib/subtext/agents/automaton"
require_relative "../../lib/subtext/agents/autonomous_agent"
require_relative "../../lib/subtext/agents/simulation_agent"
require_relative "../../lib/subtext/workspace"
require_relative "../../lib/subtext/tick_bus"
require_relative "../../lib/subtext/clocks/base_clock"
require_relative "../../lib/subtext/clocks/system_clock"
require_relative "../../lib/subtext/clocks/phase_clock"
require_relative "../../lib/subtext/interactions/interaction_lifecycle"
require_relative "../../lib/subtext/interactions/base_interaction"
require_relative "../../lib/subtext/interactions/ecosystem_interaction"
require_relative "../../lib/subtext/interactions/temporal_interaction"
require_relative "../../lib/subtext/interactions/reflective_interaction"
require_relative "../../lib/subtext/interactions/swarm_interaction"
require_relative "../../lib/subtext/interactions/hybrid_interaction"
require_relative "../../lib/subtext/engines/tick_handler"
require_relative "../../lib/subtext/engines/contextual_behavior_engine"
require_relative "../../lib/subtext/adapters/guise_vent_adapter"
require_relative "../../lib/subtext/layers/base_layer"
require_relative "../../lib/subtext/layers/behavior_stack"
require_relative "../../lib/subtext/layers/environmental_pressure_layer"
require_relative "../../lib/subtext/layers/collective_influence_layer"
require_relative "../../lib/subtext/layers/adaptive_pressure_layer"
require_relative "../../lib/subtext/layers/focus_amplifier_layer"
require_relative "../../lib/subtext/layers/creativity_amplifier_layer"
require_relative "../../lib/subtext/layers/constraint_relaxation_layer"
require_relative "../../lib/subtext/layers/role_overlay_layer"
require_relative "../../lib/subtext/layers/interaction_context_layer"
require_relative "../../lib/subtext/i18n/file_system_mapper"
require_relative "../../lib/subtext/i18n/agent_prompt_builder"
require_relative "../../lib/subtext/i18n/location_loader"
require_relative "../../lib/subtext/roles/interaction_role"
require_relative "../../lib/subtext/roles/narrator_role"
require_relative "../../lib/subtext/routing/stack_registry"
require_relative "../../lib/subtext/routing/location_handler"
require_relative "../../lib/subtext/routing/behavioral_router"
require_relative "../../lib/subtext/routing/profile_behavior_router"
require_relative "../../lib/subtext/state/relationship_index"

module Subtext
  module TestHelpers
    def clear_module_flag(mod, flag)
      mod.remove_instance_variable(flag) if mod.instance_variable_defined?(flag)
    end
  end
end

class Minitest::Test
  include Subtext::TestHelpers
end
