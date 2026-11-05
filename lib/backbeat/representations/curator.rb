module Backbeat
  module Representations
    # Curator representation — an agent for take selection and sequencing.
    # Uses musical state to recommend takes and evaluate seam quality.
    class Curator < Subtext::Representations::Base
      def after_initialize
        @recommendations_cache = nil
      end

      def recommend_take(pool_query:, candidates:, musical_state:)
        return candidates.first if candidates.size <= 1

        scored = candidates.map do |candidate|
          score = base_score(candidate, pool_query)
          score += energy_bonus(candidate, musical_state[:energy])
          score += tempo_bonus(candidate, musical_state[:tempo])
          score += section_bonus(candidate, musical_state[:section])
          [candidate, score]
        end

        scored.max_by { |_, s| s }.first
      end

      def evaluate_seam(seam:, musical_state:)
        base = seam.effective_score || 0.5
        energy = musical_state[:energy]&.dig(:energy) || 0.5
        trend = musical_state[:energy]&.dig(:trend) || :plateau

        bonus = 0.0
        bonus += 0.1 if trend == :falling && seam.relation == "change"
        bonus += 0.1 if trend == :surging && seam.relation == "wild"
        bonus += 0.05 if seam.grade == "excellent"

        { score: base + bonus, recommendation: bonus > 0.15 ? :strong : :neutral }
      end

      def should_finalise?(musical_state:)
        section = musical_state[:section]
        return false unless section
        section[:in_outro] || section[:count] > 20
      end

      private

      def base_score(candidate, pool_query)
        score = candidate.score || 0.5
        score += 0.1 if candidate.novelty&.> 0.5
        score
      end

      def energy_bonus(candidate, energy_state)
        return 0 unless energy_state && candidate.section
        target = energy_state[:energy] || 0.5
        actual = candidate.section.energy || 0.5
        # Prefer candidates close to current energy
        -((target - actual).abs * 0.1)
      end

      def tempo_bonus(candidate, tempo_state)
        return 0 unless tempo_state && candidate.take
        current_bpm = tempo_state[:bpm]
        candidate_bpm = candidate.take.bpm
        return 0 unless current_bpm && candidate_bpm
        # Prefer BPM compatibility (within 10% is good)
        ratio = candidate_bpm / current_bpm.to_f
        if ratio.between?(0.9, 1.1)
          0.1
        elsif ratio.between?(0.8, 1.2)
          0.05
        else
          -0.1
        end
      end

      def section_bonus(candidate, section_state)
        return 0 unless section_state && section_state[:kind]
        # Prefer transitions away from intros toward choruses
        case section_state[:kind]
        when "intro" then candidate.section&.kind == "chorus" ? 0.1 : 0
        when "outro" then -0.05
        else 0
        end
      end
    end
  end
end
