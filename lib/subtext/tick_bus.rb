module Subtext
  # TickBus wraps LocalBus and is the single publish point for all tick events.
  # All clocks call TickBus.publish_tick! with a rich context payload.
  # Subscribers receive: { clock:, clock_source:, scale:, at:, ...extra }
  module TickBus
	TOPIC = "subtext.tick"

	module_function

	def publish_tick!(context = {})
	  LocalBus.publish(TOPIC, **context)
	rescue ArgumentError, NoMethodError
	  if defined?(LocalBus::Message)
		LocalBus.publish(LocalBus::Message.new(TOPIC, **context))
	  else
		LocalBus.publish(TOPIC, context)
	  end
	end

	# Subscribe to all ticks (any clock, any scale).
	def subscribe(&block)
	  LocalBus.subscribe(TOPIC) do |msg|
		block.call(normalize_message(msg))
	  end
	end

	# Subscribe only to ticks from a specific clock (by name Symbol).
	def subscribe_for(clock_name, &block)
	  LocalBus.subscribe(TOPIC) do |msg|
		msg = normalize_message(msg)
		block.call(msg) if msg.data[:clock_source]&.to_sym == clock_name.to_sym
	  end
	end

	# Subscribe only to ticks at a specific scale (e.g. :realtime, :interaction, :reactive).
	def subscribe_scale(scale, &block)
	  LocalBus.subscribe(TOPIC) do |msg|
		msg = normalize_message(msg)
		block.call(msg) if msg.data[:scale]&.to_sym == scale.to_sym
	  end
	end

	def normalize_message(message)
	  return message if message.respond_to?(:data)

	  payload = if message.respond_to?(:payload)
		message.payload
	  elsif message.is_a?(Hash)
		message
	  else
		{}
	  end

	  Struct.new(:data).new(payload)
	end
  end
end
