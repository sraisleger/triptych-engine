module Backbeat
  module Dimensions
    # Tracks BPM awareness and tempo matching state.
    # Subscribes to :musical scale ticks to update current tempo.
    class TempoDimension < Subtext::BaseDimension
      def initialize(profile, config = {})
        super
        @current_bpm = config[:initial_bpm]
        @target_bpm = nil
        @bpm_history = []
        @tempo_stability = :stable
      end

      def current_state
        {
          bpm: @current_bpm,
          target_bpm: @target_bpm,
          stability: @tempo_stability,
          history: @bpm_history.last(10),
          drifting: @target_bpm && @current_bpm && (@current_bpm - @target_bpm).abs > 5
        }
      end

      def subscribe_to_tick
        Subtext::TickBus.subscribe_scale(:musical) do |msg|
          data = msg.data
          next unless data[:bpm]
          update_bpm(data[:bpm].to_f)
        end
      end

      def set_target_bpm(bpm)
        @target_bpm = bpm.to_f
        recalculate_stability
      end

      private

      def update_bpm(bpm)
        previous = @current_bpm
        @current_bpm = bpm
        @bpm_history << { bpm: bpm, at: Time.current }
        @bpm_history.shift if @bpm_history.size > 50
        recalculate_stability
        emit_state_change!(previous: { bpm: previous }, current: current_state) if previous && (previous - bpm).abs > 1
      end

      def recalculate_stability
        return @tempo_stability = :unknown unless @current_bpm && @target_bpm
        delta = (@current_bpm - @target_bpm).abs
        @tempo_stability = case delta
                           when 0..2 then :locked
                           when 2..5 then :stable
                           when 5..10 then :drifting
                           else :unstable
                           end
      end
    end
  end
end
