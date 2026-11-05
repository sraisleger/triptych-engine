module Backbeat
  module Representations
    # Performance representation — an agent as a musical performer.
    # Provides musical context for decision-making during sessions.
    class Performance < Subtext::Representations::Base
      def after_initialize
        @performance_context = {}
      end

      def current_bpm
        musical_state[:tempo]&.dig(:bpm)
      end

      def current_section
        musical_state[:section]&.dig(:section)
      end

      def current_section_kind
        musical_state[:section]&.dig(:kind)
      end

      def energy_level
        musical_state[:energy]&.dig(:energy)
      end

      def energy_trend
        musical_state[:energy]&.dig(:trend)
      end

      def building?
        musical_state[:energy]&.dig(:building) == true
      end

      def in_chorus?
        musical_state[:section]&.dig(:in_chorus) == true
      end

      def in_outro?
        musical_state[:section]&.dig(:in_outro) == true
      end

      def tempo_locked?
        musical_state[:tempo]&.dig(:stability) == :locked
      end

      def tempo_drifting?
        musical_state[:tempo]&.dig(:drifting) == true
      end

      def should_splice?
        return false unless current_section_kind
        # Suggest splice at section boundaries when energy is declining
        energy_trend == :falling && !in_outro?
      end

      def should_deepen?
        # Suggest deepen when in chorus with high energy
        in_chorus? && energy_level.to_f > 0.7
      end

      def should_wild?
        # Suggest wild when energy is surging and not in outro
        energy_trend == :surging && !in_outro?
      end

      def summary
        {
          bpm: current_bpm,
          section: "#{current_section_kind} (#{current_section})",
          energy: "#{energy_level} (#{energy_trend})",
          recommendations: {
            splice: should_splice?,
            deepen: should_deepen?,
            wild: should_wild?
          }
        }
      end

      def inspect
        "<Backbeat::Performance bpm=#{current_bpm} section=#{current_section_kind} energy=#{energy_trend}>"
      end

      private

      def musical_state
        @musical_state ||= begin
          state = @source.respond_to?(:profile_state) ? @source.profile_state : {}
          {
            tempo: state[:tempo],
            section: state[:section],
            energy: state[:energy]
          }
        end
      end
    end
  end
end
