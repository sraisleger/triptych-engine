module Subtext
  module Roles
    module EnvironmentRole
      include InteractionRole

      def environment
        @environment ||= {}
      end

      def observed_events
        @observed_events ||= []
      end

      def observe_event(event)
        @observed_events ||= []
        @observed_events << event
      end

      def set_environment(env_hash)
        previous = environment.dup
        @environment = env_hash
        observe_event({ type: :environment_set, environment: env_hash, at: current_time })
        previous
      end

      def add_influence(source, character, stressor:, valence: 0, unit: :mood)
        environment[:influences] ||= {}
        environment[:influences][source] = {
          character: character,
          stressor: stressor,
          valence: valence,
          unit: unit
        }
        observe_event({ type: :influence_added, source: source, at: current_time })
      end

      def add_subtext(key, content)
        environment[:subtext] ||= {}
        environment[:subtext][key] = content
        observe_event({ type: :subtext_added, key: key, at: current_time })
      end

      def add_weather(*conditions)
        environment[:weather] = conditions
        observe_event({ type: :weather_set, conditions: conditions, at: current_time })
      end

      def set_location(*loc_parts)
        environment[:loc] = loc_parts
        observe_event({ type: :location_set, location: loc_parts, at: current_time })
      end

      def set_time(*time_parts)
        environment[:time] = time_parts
        observe_event({ type: :time_set, time: time_parts, at: current_time })
      end

      def set_placement(placement)
        environment[:placement] = placement
        observe_event({ type: :placement_set, placement: placement, at: current_time })
      end

      def influences_for(character)
        return [] unless environment[:influences]
        environment[:influences].select { |_, v| v[:character] == character }
      end

      def subtext_for(character)
        return [] unless environment[:subtext]
        environment[:subtext].select { |_, v| v.to_s.include?(character.to_s) }
      end

      def environment_prompt_for(character)
        parts = []
        parts << "Setting: #{environment[:setting]}" if environment[:setting]
        parts << "Location: #{Array(environment[:loc]).join(', ')}" if environment[:loc]
        parts << "Time: #{Array(environment[:time]).join(', ')}" if environment[:time]
        parts << "Weather: #{Array(environment[:weather]).join(', ')}" if environment[:weather]
        parts << "Placement: #{environment[:placement]}" if environment[:placement]

        infl = influences_for(character)
        parts << "Influences: #{infl.map { |k, v| "#{k} — #{v[:stressor]} (#{v[:valence] > 0 ? '+' : ''}#{v[:valence]} #{v[:unit]})" }.join('; ')}" if infl.any?

        sub = subtext_for(character)
        parts << "Subtext: #{sub.map { |k, v| "#{k}: #{v}" }.join('; ')}" if sub.any?

        parts.any? ? parts.join("\n") : nil
      end

      def generate_from_tarot(tarot_bridge, spread_type = :storyline)
        spread = tarot_bridge.draw_spread(spread_type)
        env = {}

        if spread[:setting]
          card = spread[:setting]
          env[:setting] = card[:name]
          env[:weather] = derive_weather_from_card(card)
          env[:time] = derive_time_from_card(card)
        end

        if spread[:protagonist]
          env[:influences] = {}
          env[:influences][spread[:protagonist][:name]] = {
            character: spread[:protagonist][:name],
            stressor: spread[:protagonist][:keywords].first(2).join(' and '),
            valence: spread[:protagonist][:reversed] ? -1 : 1,
            unit: :mood
          }
        end

        if spread[:antagonist]
          env[:subtext] = {}
          env[:subtext][spread[:antagonist][:name]] = "#{spread[:antagonist][:name]} — #{spread[:antagonist][:keywords].first(3).join(', ')}"
        end

        set_environment(env)
        env
      end

      def clear_environment!
        @environment = {}
      end

      private

      def derive_weather_from_card(card)
        suit = card[:suit]&.to_sym
        mapping = {
          wands: %w[hot bright intense],
          cups: %w[humid drizzly emotional],
          swords: %w[windy sharp cold],
          pentacles: %w[stable grounded foggy],
          major: %w[ominous charged atmospheric]
        }
        mapping[suit] || %w[neutral calm]
      end

      def derive_time_from_card(card)
        suit = card[:suit]&.to_sym
        mapping = {
          wands: %w[summer afternoon],
          cups: %w[autumn evening],
          swords: %w[spring midday],
          pentacles: %w[winter night],
          major: %w[ambiguous liminal]
        }
        mapping[suit] || %w[day]
      end

      def current_time
        defined?(Time.current) ? Time.current : Time.now
      end
    end
  end
end
