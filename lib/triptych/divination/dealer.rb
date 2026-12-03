module Triptych
  module Divination
    class Dealer
      attr_reader :spread_engine, :axis_mapper, :trackset_resolver, :transition_strategy

      def initialize(spread_engine: nil, axis_mapper: nil, trackset_resolver: nil, transition_strategy: nil)
        @spread_engine = spread_engine || default_spread_engine
        @axis_mapper = axis_mapper || AxisMapper.new
        @trackset_resolver = trackset_resolver || TracksetResolver.new
        @transition_strategy = transition_strategy || Splice::TransitionStrategy.new
      end

      def offer_cards(n = 4)
        @spread_engine.offer_cards(n)
      end

      def can_draw?(cooldown_hours = 24)
        @spread_engine.can_draw_spread?(cooldown_hours)
      end

      def time_until_next(cooldown_hours = 24)
        @spread_engine.time_until_next_spread(cooldown_hours)
      end

      def draw(anchor_card_name, hexagram_state = nil)
        raw_spread = @spread_engine.generate_spread(anchor_card_name, hexagram_state)
        return raw_spread if raw_spread[:error]

        mapping = @axis_mapper.map_spread(raw_spread[:spread])

        {
          spread: raw_spread[:spread],
          template: raw_spread[:template],
          phase_mapping: raw_spread[:phase_mapping],
          summary: raw_spread[:summary],
          generated_at: raw_spread[:generated_at],
          axes: mapping[:axes],
          anchor_card: mapping[:anchor_card],
          pool_query: mapping[:pool_query],
          alignment: mapping[:alignment]
        }
      end

      def full_reading(anchor_card_name, hexagram_state = nil)
        raw = @spread_engine.full_reading(anchor_card_name, hexagram_state)
        return raw if raw[:error]

        mapping = @axis_mapper.map_spread(raw[:spread])

        trackset = @trackset_resolver.resolve(mapping[:pool_query])

        {
          **raw,
          axes: mapping[:axes],
          anchor_card: mapping[:anchor_card],
          pool_query: mapping[:pool_query],
          trackset: trackset,
          trackset_count: trackset.size
        }
      end

      def trackset_for_phase(spread_result, phase)
        pool_query = spread_result[:pool_query]
        return [] unless pool_query

        phase_query = @axis_mapper.phase_query(pool_query, phase)
        @trackset_resolver.resolve(phase_query)
      end

      def phase_sequence(spread_result)
        spread_result&.dig(:spread, :phases) || []
      end

      def current_phase(spread_result, elapsed_seconds)
        phases = phase_sequence(spread_result)
        return :opening if phases.empty?

        total_duration = estimate_session_duration(spread_result)
        return phases.first if total_duration.zero?

        phase_index = (elapsed_seconds.to_f / total_duration * phases.size).to_i
        phase_index = [phase_index, phases.size - 1].min
        phases[phase_index]
      end

      def assess_transitions(trackset)
        return [] unless trackset.is_a?(Array) && trackset.size > 1

        transitions = []
        trackset.each_cons(2) do |from_track, to_track|
          assessment = @transition_strategy.assess(from_track, to_track)
          transitions << {
            from_id: from_track[:id],
            to_id: to_track[:id],
            from_title: from_track[:title],
            to_title: to_track[:title],
            from_meter: from_track[:time_signature],
            to_meter: to_track[:time_signature],
            from_bpm: from_track[:bpm],
            to_bpm: to_track[:bpm],
            issues: assessment,
            needs_bridge: assessment.any?,
          }
        end
        transitions
      end

      def build_session_plan(trackset)
        return { segments: [], transitions: [] } unless trackset.is_a?(Array) && trackset.size > 0

        segments = []
        transitions = []

        trackset.each_with_index do |track, idx|
          segments << { type: :track, track_id: track[:id], title: track[:title], bpm: track[:bpm], time_signature: track[:time_signature], duration: track[:duration] }

          if idx < trackset.size - 1
            bridge = @transition_strategy.build_bridge(track, trackset[idx + 1])
            if bridge
              transitions << bridge
              segments << bridge
            end
          end
        end

        {
          segments: segments,
          transitions: transitions,
          transition_count: transitions.size,
          total_segments: segments.size,
        }
      end

      private

      def default_spread_engine
        Triptych::Narrative::Engines::Tarot::SpreadEngine.new
      end

      def estimate_session_duration(spread_result)
        1800
      end
    end
  end
end
