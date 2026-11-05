module WritersRoom
  module Engines
    module Tarot
      class SpreadEngine
        attr_reader :deck, :spread_builder, :alignment_resolver, :journey_dealer, :translator

        def initialize(translator: nil)
          @translator = translator || Dramatica::Integration::UniversalTranslator.new
          @alignment_resolver = AlignmentResolver.new(@translator)
          @deck = Deck.new
          @spread_builder = SpreadBuilder.new(deck: @deck, alignment_resolver: @alignment_resolver)
          @journey_dealer = JourneyDealer.new(deck: @deck)
          @last_spread_at = nil
        end

        def offer_cards(n = 4)
          @deck.offer_cards(n)
        end

        def generate_spread(selected_card_name, hexagram_state = nil, characters: [])
          template = SpreadTemplates.template_for(hexagram_state)

          spread = @spread_builder.build_from_selection(selected_card_name, hexagram_state)

          if spread.nil?
            return { error: 'Failed to generate spread — card not found' }
          end

          journeys = if characters.any?
                       @journey_dealer.deal_journeys(characters, spread, cards_per_character(template))
                     else
                       []
                     end

          phase_mapping = @spread_builder.spread_for_phases(spread)

          result = {
            spread: spread,
            template: template,
            phase_mapping: phase_mapping,
            journeys: journeys,
            summary: @spread_builder.spread_summary(spread),
            generated_at: Time.now
          }

          @last_spread_at = Time.now
          result
        end

        def can_draw_spread?(cooldown_hours = 24)
          return true unless @last_spread_at
          (Time.now - @last_spread_at) >= cooldown_hours * 3600
        end

        def time_until_next_spread(cooldown_hours = 24)
          return 0 unless @last_spread_at
          remaining = (@last_spread_at + cooldown_hours * 3600 - Time.now).to_i
          remaining > 0 ? remaining : 0
        end

        def full_reading(selected_card_name, hexagram_state = nil, characters: [])
          result = generate_spread(selected_card_name, hexagram_state, characters: characters)
          return result if result[:error]

          spread = result[:spread]
          phase_mapping = result[:phase_mapping]

          {
            **result,
            phase_cards: phase_mapping,
            dramatica_mapping: map_to_dramatica(spread),
            narrative_structure: build_narrative_structure(spread, result[:journeys])
          }
        end

        def map_to_dramatica(spread)
          all = spread[:all_cards] || []
          all.map do |card|
            domain = @translator.tarot_suit_to_domain(card[:suit]&.to_sym) if card[:suit]
            {
              card: card[:name],
              suit: card[:suit],
              domain: domain,
              role: card[:narrative_role] || Deck.new.card_type(card)
            }
          end
        end

        private

        def cards_per_character(template)
          case template[:middle_cards]
          when 1 then 2
          when 2 then 3
          when 3 then 4
          else 3
          end
        end

        def build_narrative_structure(spread, journeys)
          phases = spread[:phases]
          {
            phases: phases,
            alignment: spread[:alignment],
            character_arcs: journeys.map do |j|
              {
                character: j[:character],
                path: j[:narrative_path]
              }
            end
          }
        end
      end
    end
  end
end
