module Triptych
  module Divination
    class AxisMapper
      SUIT_TO_DOMAIN = {
        'wands'     => { domain: :rhythm,   constraint: { energy: { min: 0.6 }, favored_stems: %w[drums percussion], preferred_sections: %w[chorus instrumental] } },
        'cups'      => { domain: :voice,    constraint: { require_vocal: true, arrangement_bias: 'split_track', preferred_sections: %w[verse bridge] } },
        'swords'    => { domain: :texture,  constraint: { favored_stems: %w[fx synth brass], allow_grades: %w[excellent good risky], spectral_flux_bias: true } },
        'pentacles' => { domain: :foundation, constraint: { favored_stems: %w[bass drums], tempo_tightness: 0.05, preferred_seam_strategy: 'hard_cut' } }
      }.freeze

      CARD_TYPE_TO_SELECTION = {
        major: :work,
        court: :voice,
        minor: :beat
      }.freeze

      REVERSAL_INVERSIONS = {
        require_vocal:     { inverted: { require_vocal: false, prefer_instrumental: true } },
        tempo:             { inverted: { tempo_mode: :halftime_or_doubletime } },
        arrangement_bias:  { inverted: { arrangement_bias: 'stripped' } },
        allow_grades:      { inverted: { allow_grades: %w[excellent good risky] } }
      }.freeze

      PHASE_CONSTRAINTS = {
        opening:         { energy_bias: { max: 0.5 }, slot_weights: { deepen: 1.5, shift: 1.2, change: 0.8, wild: 0.3 } },
        rising_action:   { energy_trend: :non_decreasing, slot_weights: { deepen: 1.0, shift: 1.0, change: 1.5, wild: 0.8 } },
        midpoint:        { slot_weights: { deepen: 0.8, shift: 1.0, change: 1.0, wild: 2.0 } },
        climax:          { energy_bias: { min: 0.7 }, preferred_sections: %w[chorus], slot_weights: { deepen: 0.6, shift: 1.0, change: 1.2, wild: 1.0 } },
        resolution:      { energy_bias: { max: 0.4 }, preferred_sections: %w[outro], slot_weights: { deepen: 1.2, shift: 1.0, change: 0.6, wild: 0.4 } }
      }.freeze

      MINOR_RANK_TO_INTENSITY = {
        1  => { density: :sparse },
        2  => { density: :sparse },
        3  => { density: :light },
        4  => { density: :light },
        5  => { density: :moderate },
        6  => { density: :moderate },
        7  => { density: :moderate },
        8  => { density: :dense },
        9  => { density: :dense },
        10 => { density: :dense }
      }.freeze

      def initialize(translator = nil)
        @translator = translator
      end

      def map_card(card)
        return nil unless card

        suit = card[:suit]&.to_s&.downcase
        reversed = card[:reversed]
        card_type = determine_card_type(card)
        rank = card[:rank]

        base = {}

        if SUIT_TO_DOMAIN.key?(suit)
          domain_info = SUIT_TO_DOMAIN[suit]
          base.merge!(domain_info[:constraint])
          base[:domain] = domain_info[:domain]
        end

        case card_type
        when :major
          base[:selects] = :work
          base[:archetype_key] = card[:name]
        when :court
          base[:selects] = :voice
          base[:vocal_character] = card[:name]
        when :minor
          base[:selects] = :beat
          intensity = MINOR_RANK_TO_INTENSITY[rank] || { density: :moderate }
          base[:density] = intensity[:density]
        end

        if reversed
          base = apply_reversal(base)
          base[:reversed] = true
        end

        base[:card_name] = card[:name]
        base[:card_type] = card_type
        base[:suit] = suit
        base
      end

      def map_spread(spread)
        return { axes: [], pool_query: {} } unless spread && spread[:all_cards]

        axes = spread[:all_cards].map { |card| map_card(card) }.compact

        anchor = axes.find { |a| a[:card_type] == :major } || axes.first
        pool_query = compose_pool_query(axes, anchor)

        {
          axes: axes,
          anchor_card: anchor,
          pool_query: pool_query,
          alignment: spread[:alignment]
        }
      end

      def phase_query(pool_query, phase)
        phase_constraint = PHASE_CONSTRAINTS[phase] || {}

        merged = pool_query.dup

        if phase_constraint[:energy_bias]
          energy = merged[:energy] || {}
          if phase_constraint[:energy_bias][:min]
            energy[:min] = [energy[:min] || 0, phase_constraint[:energy_bias][:min]].max
          end
          if phase_constraint[:energy_bias][:max]
            energy[:max] = phase_constraint[:energy_bias][:max]
          end
          merged[:energy] = energy
        end

        if phase_constraint[:preferred_sections]
          existing = merged[:preferred_sections] || []
          merged[:preferred_sections] = (existing + phase_constraint[:preferred_sections]).uniq
        end

        if phase_constraint[:energy_trend] == :non_decreasing
          merged[:energy_trend] = :non_decreasing
        end

        merged[:slot_weights] = phase_constraint[:slot_weights] || {}
        merged
      end

      def compose_pool_query(axes, anchor)
        query = {
          works: [],
          style_cohorts: [],
          section_kinds: [],
          energy: {},
          tempo: {},
          time_signature: nil,
          require_vocal: false,
          stem_bias: {},
          allow_grades: %w[excellent good],
          arrangement_bias: 'full'
        }

        axes.each do |axis|
          case axis[:selects]
          when :work
            query[:works] << axis[:archetype_key] if axis[:archetype_key]
          when :voice
            query[:require_vocal] = true if axis[:require_vocal]
            query[:arrangement_bias] = axis[:arrangement_bias] if axis[:arrangement_bias]
          when :beat
            query[:energy] = query[:energy].merge(axis[:energy] || {})
            query[:tempo] = query[:tempo].merge(axis[:tempo] || {})
          end

          if axis[:require_vocal]
            query[:require_vocal] = true
          end

          if axis[:prefer_instrumental]
            query[:require_vocal] = false
            query[:prefer_instrumental] = true
          end

          if axis[:arrangement_bias]
            query[:arrangement_bias] = axis[:arrangement_bias]
          end

          if axis[:favored_stems]
            axis[:favored_stems].each do |stem|
              query[:stem_bias][stem.to_sym] = (query[:stem_bias][stem.to_sym] || 1.0) + 0.2
            end
          end

          if axis[:preferred_sections]
            query[:section_kinds] = (query[:section_kinds] + axis[:preferred_sections]).uniq
          end

          if axis[:allow_grades]
            query[:allow_grades] = (query[:allow_grades] + axis[:allow_grades]).uniq
          end

          if axis[:tempo_tightness]
            query[:tempo][:tightness] = axis[:tempo_tightness]
          end

          if axis[:tempo_mode]
            query[:tempo][:mode] = axis[:tempo_mode]
          end

          if axis[:preferred_seam_strategy]
            query[:preferred_seam_strategy] = axis[:preferred_seam_strategy]
          end
        end

        # Meter constraint: anchor card's suit determines session meter.
        # Rhythm/foundation suits (wands, pentacles) lock to 4/4 for groove stability.
        # Voice/texture suits (cups, swords) allow both meters.
        # Reversed anchor opens the door to cross-meter sessions via transition strategies.
        if anchor && anchor[:suit]
          case anchor[:suit]
          when 'wands', 'pentacles'
            query[:time_signature] = anchor[:reversed] ? nil : '4/4'
          when 'cups', 'swords'
            # Allow both meters — transition strategy handles bridges
            query[:time_signature] = nil
          end
        end

        query.delete(:stem_bias) if query[:stem_bias].empty?
        query.delete(:section_kinds) if query[:section_kinds].empty?
        query.delete(:energy) if query[:energy].empty?
        query.delete(:tempo) if query[:tempo].empty?
        query.delete(:time_signature) if query[:time_signature].nil?
        query
      end

      private

      def determine_card_type(card)
        return :major if card[:suit] == 'major'
        rank = card[:rank]
        return :court if rank.is_a?(Integer) && rank.between?(11, 14)
        :minor
      end

      def apply_reversal(constraint)
        result = constraint.dup

        if constraint[:require_vocal]
          result.delete(:require_vocal)
          result[:prefer_instrumental] = true
        end

        if constraint[:arrangement_bias] == 'full' || constraint[:arrangement_bias] == 'split_track'
          result[:arrangement_bias] = 'stripped'
        end

        if constraint[:allow_grades] && !constraint[:allow_grades].include?('risky')
          result[:allow_grades] = %w[excellent good risky]
        end

        if constraint[:tempo].nil? && constraint[:tempo_tightness]
          result[:tempo_mode] = :halftime_or_doubletime
          result.delete(:tempo_tightness)
        end

        result
      end
    end
  end
end
