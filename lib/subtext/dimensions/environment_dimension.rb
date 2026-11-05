module Subtext
  module Dimensions
    class EnvironmentDimension < Subtext::BaseDimension
      def initialize(profile, config = {})
        super
        @environment = config[:initial_environment] || {}
        @influences = {}
        @subtext_pressure = {}
        @weather = config[:weather] || []
        @time_of_day = config[:time_of_day] || []
        @location = config[:location] || []
        @placement = config[:placement]
      end

      def current_state
        {
          environment: @environment.dup,
          influences: @influences.dup,
          subtext_pressure: @subtext_pressure.dup,
          weather: @weather.dup,
          time_of_day: @time_of_day.dup,
          location: @location.dup,
          placement: @placement,
          pressure_level: calculate_pressure_level
        }
      end

      def set_environment(env_hash)
        previous = current_state
        @environment = env_hash
        @weather = Array(env_hash[:weather]) if env_hash[:weather]
        @time_of_day = Array(env_hash[:time]) if env_hash[:time]
        @location = Array(env_hash[:loc]) if env_hash[:loc]
        @placement = env_hash[:placement] if env_hash[:placement]
        emit_state_change!(previous: previous, current: current_state)
      end

      def add_influence(source, character:, stressor:, valence: 0, unit: :mood)
        previous = current_state
        @influences[source] = {
          character: character,
          stressor: stressor,
          valence: valence,
          unit: unit
        }
        emit_state_change!(previous: previous, current: current_state)
      end

      def add_subtext_pressure(key, content)
        previous = current_state
        @subtext_pressure[key] = content
        emit_state_change!(previous: previous, current: current_state)
      end

      def influences_for(character)
        @influences.select { |_, v| v[:character] == character }
      end

      def subtext_pressure_for(character)
        @subtext_pressure.select { |_, v| v.to_s.include?(character.to_s) }
      end

      def pressure_level_for(character)
        infl = influences_for(character)
        return 0.0 if infl.empty?
        infl.values.sum { |v| v[:valence].to_f } / infl.size.to_f
      end

      def handle_interaction_phase(phase, interaction_type = nil)
        case phase
        when :setup, :opening
          apply_environmental_setup
        when :production, :rising_action
          intensify_influences
        when :evaluation, :climax
          peak_pressure
        when :resolution, :closing
          release_pressure
        end
      end

      def environment_context_for_prompt(character)
        parts = []
        parts << "Setting: #{@environment[:setting]}" if @environment[:setting]
        parts << "Location: #{@location.join(', ')}" if @location.any?
        parts << "Time: #{@time_of_day.join(', ')}" if @time_of_day.any?
        parts << "Weather: #{@weather.join(', ')}" if @weather.any?
        parts << "Placement: #{@placement}" if @placement

        infl = influences_for(character)
        parts << "Influences: #{infl.map { |k, v| "#{k} — #{v[:stressor]} (#{v[:valence] > 0 ? '+' : ''}#{v[:valence]} #{v[:unit]})" }.join('; ')}" if infl.any?

        sub = subtext_pressure_for(character)
        parts << "Subtext pressure: #{sub.map { |k, v| "#{k}: #{v}" }.join('; ')}" if sub.any?

        parts.any? ? parts.join("\n") : nil
      end

      private

      def calculate_pressure_level
        return 0.0 if @influences.empty?
        @influences.values.sum { |v| v[:valence].to_f } / @influences.size.to_f
      end

      def apply_environmental_setup
        @influences.transform_values! { |v| v.merge(intensity: 0.5) }
      end

      def intensify_influences
        @influences.transform_values! do |v|
          current = v[:intensity] || 0.5
          v.merge(intensity: [current + 0.2, 1.0].min)
        end
      end

      def peak_pressure
        @influences.transform_values! { |v| v.merge(intensity: 1.0) }
      end

      def release_pressure
        @influences.transform_values! do |v|
          current = v[:intensity] || 1.0
          v.merge(intensity: [current - 0.3, 0.0].max)
        end
      end
    end
  end
end
