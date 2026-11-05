module Subtext
  module Events
	# Facade for appending and replaying event streams.
	# All writes go through here so we can easily swap storage backends later.
	module EventStore
	  module_function

	  # Append a new event to the store.
	  # aggregate: any object responding to .class.name and .id (or a plain string id)
	  # event_type: Symbol or String identifying the domain event
	  # payload: Hash of event data
	  # clock_source: optional Symbol identifying which clock triggered this (e.g. :system, :phase)
	  def append(aggregate, event_type:, payload: {}, clock_source: nil)
		agg_id   = aggregate.respond_to?(:id) ? aggregate.id.to_s : aggregate.to_s
		agg_type = aggregate.respond_to?(:class) ? aggregate.class.name : aggregate.to_s
		seq      = next_sequence(agg_id)

		SubtextEvent.create!(
		  aggregate_type: agg_type,
		  aggregate_id:   agg_id,
		  event_type:     event_type.to_s,
		  payload:        payload,
		  clock_source:   clock_source&.to_s,
		  sequence:       seq
		)
	  end

	  # Return ordered event stream for an aggregate id.
	  def stream_for(aggregate_id)
		SubtextEvent.for_aggregate(aggregate_id.to_s)
	  end

	  # Replay all events for an aggregate onto a fresh object.
	  # The aggregate must respond to #apply(event).
	  def replay(aggregate)
		stream_for(aggregate.id).each do |e|
		  aggregate.apply(e)
		rescue => e
		  warn "[Subtext::EventStore] Skipping malformed event #{e&.id}: #{e.message}"
		  next
		end
		aggregate
	  end

	  # Return recent events across all aggregates, optionally filtered.
	  def recent(limit: 50, event_type: nil, clock_source: nil)
		scope = SubtextEvent.order(created_at: :desc).limit(limit)
		scope = scope.of_type(event_type) if event_type
		scope = scope.from_clock(clock_source) if clock_source
		scope
	  end

	  private

	  def next_sequence(aggregate_id)
		SubtextEvent.where(aggregate_id: aggregate_id).maximum(:sequence).to_i + 1
	  end

	  module_function :next_sequence
	end
  end
end
