module Triptych
  module Analysis
    class SeamScorer
      WEIGHTS = {
        correlation: 0.30,
        tempo: 0.30,
        energy: 0.20,
        kind_affinity: 0.15,
        spectral: 0.05
      }.freeze

      KIND_AFFINITY = {
        %w[chorus chorus] => 1.0,
        %w[verse verse] => 0.8,
        %w[verse chorus] => 0.9,
        %w[chorus verse] => 0.7,
        %w[intro verse] => 0.6,
        %w[verse bridge] => 0.5,
        %w[chorus bridge] => 0.5,
        %w[bridge chorus] => 0.6,
        %w[instrumental instrumental] => 0.7,
        %w[outro instrumental] => 0.4,
        %w[intro intro] => 0.5,
        %w[outro outro] => 0.5
      }.freeze

      TEMPO_TOLERANCE = 0.015   # 1.5% within = perfect match
      TEMPO_BRIDGE_MAX = 0.20   # ±20% viable for tempo_bridge

      attr_reader :from_section, :to_section, :alignment

      def initialize(from_section:, to_section:, alignment:)
        @from_section = from_section
        @to_section = to_section
        @alignment = alignment
      end

      def call
        features = compute_features
        score = compute_score(features)
        grade = grade_for(score)
        strategy = bridge_strategy(features)
        quantize = recommend_quantize(features)
        crossfade_ms = recommend_crossfade(features, strategy)

        {
          score: score.round(4),
          grade: grade,
          bridge_strategy: strategy,
          quantize: quantize,
          crossfade_ms: crossfade_ms,
          tempo_ratio: features[:tempo_ratio],
          energy_delta: features[:energy_delta],
          features: features
        }
      end

      private

      def compute_features
        from_take = from_section.take
        to_take = to_section.take

        from_bpm = from_take.bpm.to_f
        to_bpm = to_take.bpm.to_f
        tempo_ratio = to_bpm > 0 ? to_bpm / from_bpm : 1.0

        from_energy = from_section.energy.to_f
        to_energy = to_section.energy.to_f
        energy_delta = to_energy - from_energy

        corr = alignment[:correlation]

        {
          correlation: corr,
          tempo_ratio: tempo_ratio,
          energy_delta: energy_delta,
          kind_affinity: kind_affinity_score,
          spectral: spectral_similarity
        }
      end

      def compute_score(features)
        # Correlation component
        corr = features[:correlation]
        corr_score = corr.nil? ? 0.3 : corr

        # Tempo component
        tempo_ratio = features[:tempo_ratio]
        tempo_delta = (tempo_ratio - 1.0).abs
        if tempo_delta <= TEMPO_TOLERANCE
          tempo_score = 1.0
        elsif tempo_delta >= TEMPO_BRIDGE_MAX
          tempo_score = 0.0
        else
          tempo_score = 1.0 - (tempo_delta / TEMPO_BRIDGE_MAX)
        end

        # Energy continuity — reward rises into chorus
        energy_delta = features[:energy_delta]
        if to_section.kind == "chorus" && energy_delta > 0
          energy_score = [1.0, 1.0 - (energy_delta.abs * 0.5)].max
        else
          energy_score = 1.0 - energy_delta.abs
        end
        energy_score = [0.0, energy_score].max

        # Kind affinity
        kind_score = features[:kind_affinity]

        # Spectral
        spectral_score = features[:spectral]

        score = (
          corr_score * WEIGHTS[:correlation] +
          tempo_score * WEIGHTS[:tempo] +
          energy_score * WEIGHTS[:energy] +
          kind_score * WEIGHTS[:kind_affinity] +
          spectral_score * WEIGHTS[:spectral]
        )

        [0.0, [1.0, score].min].max
      end

      def kind_affinity_score
        key = [from_section.kind, to_section.kind].map(&:to_s)
        KIND_AFFINITY[key] || 0.3
      end

      def spectral_similarity
        # Without stored fingerprints, use energy+onset_density cosine similarity
        from_vec = [from_section.energy.to_f, from_section.onset_density.to_f]
        to_vec = [to_section.energy.to_f, to_section.onset_density.to_f]

        dot = from_vec.zip(to_vec).sum { |a, b| a * b }
        mag_a = Math.sqrt(from_vec.sum { |v| v**2 })
        mag_b = Math.sqrt(to_vec.sum { |v| v**2 })

        return 0.5 if mag_a < 1e-10 || mag_b < 1e-10
        (dot / (mag_a * mag_b)).clamp(0.0, 1.0)
      end

      def grade_for(score)
        case score
        when 0.85..1.0 then "excellent"
        when 0.70..0.85 then "good"
        when 0.55..0.70 then "usable"
        else "risky"
        end
      end

      def bridge_strategy(features)
        corr = features[:correlation]
        tempo_ratio = features[:tempo_ratio]
        tempo_delta = (tempo_ratio - 1.0).abs

        return "hard_cut" if corr && corr > 0.95 && tempo_delta <= TEMPO_TOLERANCE
        return "tempo_bridge" if tempo_delta > TEMPO_TOLERANCE && tempo_delta <= TEMPO_BRIDGE_MAX
        "crossfade"
      end

      def recommend_quantize(features)
        # Bar for same-BPM shifts, section for large changes
        tempo_delta = (features[:tempo_ratio] - 1.0).abs
        tempo_delta <= TEMPO_TOLERANCE ? "bar" : "section"
      end

      def recommend_crossfade(features, strategy)
        case strategy
        when "hard_cut" then 0
        when "tempo_bridge" then 500
        else
          quantize = recommend_quantize(features)
          { "section" => 320, "bar" => 180, "beat" => 60 }[quantize] || 320
        end
      end

      class << self
        def score(from_section:, to_section:, alignment:)
          new(from_section:, to_section:, alignment:).call
        end
      end
    end
  end
end
