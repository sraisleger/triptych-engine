module WritersRoom
  module Engines
    module Tarot
      class Deck
        attr_reader :cards, :drawn

        def initialize(data = nil)
          @data = data || WritersRoom::Engines::Divination::TarotData
          @cards = @data.all_cards.dup
          @drawn = []
        end

        def size
          @cards.size
        end

        def remaining
          @cards.size
        end

        def shuffle!
          @cards.shuffle!
          self
        end

        def reset!
          @cards = @data.all_cards.dup
          @drawn = []
          self
        end

        def draw(reversed = true)
          card = @cards.shift
          return nil unless card
          enrich_card(card, reversed)
        end

        def draw_n(n, reversed = true)
          n.times.map { draw(reversed) }.compact
        end

        def draw_major(reversed = true)
          card = @data.major_arcana.sample
          return nil unless card
          remove_from_pool(card)
          enrich_card(card, reversed)
        end

        def draw_minor(reversed = true)
          card = @data.minor_arcana.sample
          return nil unless card
          remove_from_pool(card)
          enrich_card(card, reversed)
        end

        def draw_court(reversed = true)
          card = @data.court_cards.sample
          return nil unless card
          remove_from_pool(card)
          enrich_card(card, reversed)
        end

        def draw_from_named(name, reversed = true)
          card = @data.find_by_name(name)
          return nil unless card
          remove_from_pool(card)
          enrich_card(card, reversed)
        end

        def offer_cards(n = 4)
          @data.major_arcana.sample(n).map { |c| enrich_card(c, false) }
        end

        def deal_system_card(n = 16)
          pool = @data.minor_arcana.sample(n)
          card = pool.shift
          return nil unless card
          remove_from_pool(card)
          enrich_card(card, true)
        end

        def card_type(card)
          return :unknown unless card
          return :major if card[:suit] == 'major'
          rank = card[:rank]
          return :court if rank.is_a?(Integer) && rank.between?(11, 14)
          :minor
        end

        def narrative_role(card)
          case card_type(card)
          when :court then :character
          when :major then :theme
          when :minor then :beat
          else :unknown
          end
        end

        private

        def enrich_card(card, allow_reversed = true)
          return nil unless card
          enriched = card.dup
          enriched[:reversed] = allow_reversed && rand(2) == 0
          enriched[:upright_meanings] = card[:upright]
          enriched[:reversed_meanings] = card[:reversed]
          enriched[:card_type] = card_type(card)
          enriched[:narrative_role] = narrative_role(card)
          @drawn << enriched
          enriched
        end

        def remove_from_pool(card)
          @cards.delete_if { |c| c[:name] == card[:name] }
        end
      end
    end
  end
end
