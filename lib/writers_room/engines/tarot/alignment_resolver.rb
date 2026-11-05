module WritersRoom
  module Engines
    module Tarot
      class AlignmentResolver
        attr_reader :translator

        def initialize(translator = nil)
          @translator = translator || Dramatica::Integration::UniversalTranslator.new
        end

        OPPOSED_DOMAINS = {
          mind: :physics,
          physics: :mind,
          universe: :psychology,
          psychology: :universe
        }.freeze

        def determine_alignment(player_card, system_card)
          player_domain = domain_for_card(player_card)
          system_domain = domain_for_card(system_card)

          return :aligned if player_domain == system_domain
          return :opposed if opposed_domains?(player_domain, system_domain)

          :orthogonal
        end

        def alignment_description(alignment)
          {
            aligned: 'Harmony, direct path, smooth arc',
            orthogonal: 'Tension at cross-purposes, complication',
            opposed: 'Direct conflict, dramatic clash'
          }[alignment] || 'Unknown alignment'
        end

        def cards_between(alignment)
          {
            aligned: 1,
            orthogonal: 2,
            opposed: 3
          }[alignment] || 1
        end

        def phase_sequence(alignment)
          case alignment
          when :aligned
            %i[opening rising_action resolution]
          when :orthogonal
            %i[opening rising_action midpoint resolution]
          when :opposed
            %i[opening rising_action midpoint climax resolution]
          else
            %i[opening rising_action resolution]
          end
        end

        private

        def domain_for_card(card)
          return nil unless card && card[:suit]
          suit = card[:suit].to_sym
          @translator.tarot_suit_to_domain(suit)
        end

        def opposed_domains?(d1, d2)
          return false unless d1 && d2
          OPPOSED_DOMAINS[d1] == d2
        end
      end
    end
  end
end
