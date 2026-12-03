return if defined?(Subtext::VERSION)

require "zeitwerk"
require "active_record"
require "active_support/all"
require "local_bus"
# require "guise"
require "vent"
require "reg"
require "rez"

unless defined?(Guise::Actor)
  module ::Guise
	class Actor
	  def initialize(name: nil, **_opts)
		@name = name
	  end

	  def acting_as(role_mod)
		before = singleton_methods
		extend(role_mod)

		yield(self)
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
end

loader = Zeitwerk::Loader.new
loader.tag = "subtext"
loader.push_dir(File.expand_path("subtext", __dir__))
loader.inflector.inflect(
  "i18n"                   => "I18n",
  "i18n_behavioral_router" => "I18nBehavioralRouter",
  "tick_bus"               => "TickBus"
)
loader.setup

# Main module for the Subtext behavioral runtime.
#
# Subtext provides profile-driven behavioral orchestration for adaptive agents.
# It weaves together event-sourced persistence, tri-layer behavior routing,
# and clock-driven tick orchestration.
#
# @example Boot the system
#   Subtext.boot!
#
module Subtext
  class Error < StandardError; end

  class << self
	# Yield self to a block for configuration.
	#
	# @yield [Subtext] the module itself
	# @return [void]
	def configure
	  yield self if block_given?
	end

	# Context modifier factory: deadline pressure.
	# @param level [Symbol, Numeric] intensity level
	# @return [Subtext::Representations::ContextModifier]
	def deadline_pressure(level) = Representations::ContextModifier.new(:deadline_pressure, level)

	# Context modifier factory: emotional state.
	# @param em [Symbol] the emotion identifier
	# @param int [Symbol] intensity (:low, :med, :high)
	# @return [Subtext::Representations::ContextModifier]
	def emotional_state(em, int = :med) = Representations::ContextModifier.new(:emotional_state, int, emotion: em)

	# Context modifier factory: focus mode.
	# @param type [Symbol] focus type (e.g. :deep, :shallow)
	# @return [Subtext::Representations::ContextModifier]
	def focus_mode(type = :deep)        = Representations::ContextModifier.new(:focus, :high, mode: type)

	# Context modifier factory: collaboration style.
	# @param style [Symbol] collaboration style
	# @return [Subtext::Representations::ContextModifier]
	def collaboration_style(style)      = Representations::ContextModifier.new(:collaboration, :medium, style: style)
  end

  # Boot the Subtext system.
  #
  # Performs the full initialization sequence:
  # 1. Registers the Rez URI handler for the +subtext:+ scheme
  # 2. Ensures a default SystemClock is registered
  # 3. Subscribes the TickHandler to the LocalBus tick pipeline
  # 4. Installs the GuiseVentAdapter to forward Guise lifecycle events
  # 5. Loads i18n-driven location stacks for startup routing consistency
  #
  # Idempotent — safe to call multiple times.
  #
  # @return [Subtext] self
  def self.boot!
	Rez.register_handler("subtext", Subtext::Routing::LocationHandler)
	Subtext::Clocks::ClockRegistry.ensure_defaults!
	Subtext::Engines::TickHandler.subscribe!
	Subtext::Adapters::GuiseVentAdapter.install!
	Subtext::I18n::LocationLoader.load!(reload: true, strict: false)
	self
  end

  # @return [String] the current gem version
  def self.version = Subtext::VERSION
end
