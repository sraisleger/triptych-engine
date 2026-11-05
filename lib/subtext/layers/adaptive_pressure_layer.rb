module Subtext
  module Layers
	class AdaptivePressureLayer < BaseLayer
	  HISTORY_WINDOW = 5

	  attr_reader :agent_id, :region

	  def initialize(agent_id: nil, region: nil, **opts)
		super(**opts)
		@agent_id         = agent_id
		@region           = region
		@pressure_history = []
		@last_trend       = nil
	  end

	  protected

	  def transform(state)
		agent_id = state[:agent]&.id || @agent_id
		current = state.fetch(:resource_pressure, state.fetch(:noise_level, 0.3))
		@pressure_history << current.to_f
		@pressure_history.shift if @pressure_history.size > HISTORY_WINDOW

		trend  = calculate_trend
		result = apply_trend_modifiers(state.dup, trend)

		if trend != @last_trend && agent_id
		  emit_trend_event(agent_id, state[:region] || @region, trend, current)
		  @last_trend = trend
		end

		result
	  end

	  private

	  def calculate_trend
		return :stable if @pressure_history.size < 3

		recent = @pressure_history.last(3)
		if recent.each_cons(2).all? { |a, b| b > a }
		  :increasing
		elsif recent.each_cons(2).all? { |a, b| b < a }
		  :decreasing
		else
		  :stable
		end
	  end

	  def apply_trend_modifiers(state, trend)
		case trend
		when :increasing
		  state.merge(
			efficiency_mode:      true,
			creativity_modifier:  (state[:creativity_modifier] || 1.0) * 0.7,
			exploration_modifier: (state[:exploration_modifier] || 1.0) * 0.8,
			pressure_trend:       :increasing
		  )
		when :decreasing
		  state.merge(
			expansion_mode:       true,
			creativity_modifier:  (state[:creativity_modifier] || 1.0) * 1.3,
			exploration_modifier: (state[:exploration_modifier] || 1.0) * 1.2,
			pressure_trend:       :decreasing
		  )
		else
		  state.merge(pressure_trend: :stable)
		end
	  end

	  def emit_trend_event(agent_id, region, trend, current_pressure)
		Subtext::Events::EventStore.append(
		  agent_id.to_s,
		  event_type: "pressure_trend_updated",
		  payload:    {
			agent_id:         agent_id,
			region:           region,
			trend_vector:     trend,
			current_pressure: current_pressure,
			history:          @pressure_history.dup
		  }
		)
	  end
	end
  end
end
