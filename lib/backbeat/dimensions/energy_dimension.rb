module Backbeat
  module Dimensions
    # Tracks musical energy/intensity across the session.
    # Subscribes to :musical scale ticks to build an energy profile.
    class EnergyDimension < Subtext::BaseDimension
      def initialize(profile, config = {})
        super
        @current_energy = nil
        @energy_history = []
        @peak_energy = 0.0
        @avg_energy = 0.0
        @trend = :unknown
      end

      def current_state
        {
          energy: @current_energy,
          peak: @peak_energy,
          average: @avg_energy,
          trend: @trend,
          history: @energy_history.last(20),
          building: @trend == :rising,
          declining: @trend == :falling
        }
      end

      def subscribe_to_tick
        Subtext::TickBus.subscribe_scale(:musical) do |msg|
          data = msg.data
          next unless data[:energy]
          update_energy(data[:energy].to_f)
        end
      end

      private

      def update_energy(energy)
        previous = @current_energy
        @current_energy = energy
        @peak_energy = [(@peak_energy || 0), energy].max
        @energy_history << { energy: energy, at: Time.current }
        @energy_history.shift if @energy_history.size > 100
        recalculate_avg
        recalculate_trend
        emit_state_change!(previous: { energy: previous }, current: current_state) if previous && (previous - energy).abs > 0.1
      end

      def recalculate_avg
        return if @energy_history.empty?
        @avg_energy = @energy_history.sum { |h| h[:energy] } / @energy_history.size
      end

      def recalculate_trend
        return @trend = :unknown if @energy_history.size < 3
        recent = @energy_history.last(5).map { |h| h[:energy] }
        first_half = recent[0...recent.size / 2].sum.to_f / (recent.size / 2)
        second_half = recent[recent.size / 2..].sum.to_f / (recent.size - recent.size / 2)
        delta = second_half - first_half
        @trend = case delta
                 when -0.05..0.05 then :plateau
                 when 0.05..0.2 then :rising
                 when 0.2..Float::INFINITY then :surging
                 when -0.2..-0.05 then :falling
                 else :crashing
                 end
      end
    end
  end
end
