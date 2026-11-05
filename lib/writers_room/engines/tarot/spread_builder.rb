module WritersRoom
  module Engines
    module Tarot
      class SpreadBuilder
        attr_reader :alignment_resolver, :deck

        def initialize(deck: nil, alignment_resolver: nil)
          @deck = deck || Deck.new
          @alignment_resolver = alignment_resolver || AlignmentResolver.new
        end

        def build(player_card, system_card, hexagram_state = nil)
          alignment = @alignment_resolver.determine_alignment(player_card, system_card)
          cards_between = @alignment_resolver.cards_between(alignment)
          phases = @alignment_resolver.phase_sequence(alignment)

          middle_cards = @deck.draw_n(cards_between)

          {
            player_endpoint: player_card,
            system_endpoint: system_card,
            middle_cards: middle_cards,
            alignment: alignment,
            alignment_description: @alignment_resolver.alignment_description(alignment),
            phases: phases,
            hexagram_state: hexagram_state,
            all_cards: [player_card, *middle_cards, system_card].compact
          }
        end

        def build_from_selection(selected_card_name, hexagram_state = nil)
          @deck.shuffle!
          player_card = @deck.draw_from_named(selected_card_name, false)
          return nil unless player_card

          system_card = @deck.deal_system_card(16)
          return nil unless system_card

          build(player_card, system_card, hexagram_state)
        end

        def spread_for_phases(spread)
          phases = spread[:phases]
          cards = spread[:all_cards]
          return {} if phases.empty? || cards.empty?

          mapping = {}
          phases.each_with_index do |phase, idx|
            mapping[phase] = cards[idx] if cards[idx]
          end
          mapping
        end

        def spread_summary(spread)
          return 'No spread' unless spread
          parts = []
          parts << "Player: #{spread[:player_endpoint][:name]}"
          spread[:middle_cards].each_with_index do |card, i|
            parts << "Middle #{i + 1}: #{card[:name]}"
          end
          parts << "System: #{spread[:system_endpoint][:name]}"
          parts << "Alignment: #{spread[:alignment]} (#{spread[:alignment_description]})"
          parts.join(' | ')
        end
      end
    end
  end
end
