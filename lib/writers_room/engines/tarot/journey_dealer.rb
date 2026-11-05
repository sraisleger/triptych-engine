module WritersRoom
  module Engines
    module Tarot
      class JourneyDealer
        attr_reader :deck

        def initialize(deck: nil)
          @deck = deck || Deck.new
        end

        def deal_journey(character_name, spread, cards_per_character = 3)
          player_card = spread[:player_endpoint]
          system_card = spread[:system_endpoint]

          journey_cards = @deck.draw_n(cards_per_character)

          {
            character: character_name,
            player_anchor: player_card,
            journey: journey_cards,
            system_anchor: system_card,
            narrative_path: build_path_description(player_card, journey_cards, system_card)
          }
        end

        def deal_journeys(character_names, spread, cards_per_character = 3)
          character_names.map do |name|
            deal_journey(name, spread, cards_per_character)
          end
        end

        def journey_for_phase(journey, phase)
          case phase
          when :opening
            journey[:player_anchor]
          when :resolution
            journey[:system_anchor]
          when :rising_action, :midpoint, :climax
            idx = { rising_action: 0, midpoint: 1, climax: 2 }[phase]
            journey[:journey][idx] || journey[:journey].last
          else
            journey[:journey].first
          end
        end

        def journey_summary(journey)
          parts = []
          parts << "#{journey[:character]}:"
          parts << journey[:player_anchor][:name]
          journey[:journey].each { |c| parts << c[:name] }
          parts << journey[:system_anchor][:name]
          parts.join(' → ')
        end

        private

        def build_path_description(player_card, journey_cards, system_card)
          path = [player_card[:name]]
          journey_cards.each { |c| path << c[:name] }
          path << system_card[:name]
          path.join(' → ')
        end
      end
    end
  end
end
