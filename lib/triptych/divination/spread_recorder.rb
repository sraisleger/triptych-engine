# frozen_string_literal: true

module Triptych
  module Divination
    # Persists a Dealer#draw result as a Triptych::Spread + SpreadCards.
    #
    # mode "daily"    — the ritual spread: one active per listener for 24h;
    #                   Spread.for_listener and the session stage read it.
    # mode "practice" — an exploratory reading that never consumes the day.
    # `extra` lands in spread_data (deck, album card, offer seed...).
    class SpreadRecorder
      MODES = %w[daily practice].freeze

      def initialize(dealer:)
        @dealer = dealer
      end

      def call(result, listener:, mode: "daily", anchor_name: nil, extra: {})
        mode = MODES.include?(mode.to_s) ? mode.to_s : "daily"
        now = Time.current
        spread = Triptych::Spread.create!(
          listener: listener,
          anchor_card_name: result[:anchor_card]&.dig(:card_name) || anchor_name,
          alignment: result[:alignment].to_s,
          template_name: result.dig(:template, :name),
          spread_data: {
            "mode" => mode,
            "phases" => result.dig(:spread, :phases).map(&:to_s),
            "all_cards" => Array(result.dig(:spread, :all_cards)).map { |c| serialize_card(c) },
            "alignment" => result[:alignment].to_s,
            "alignment_description" => result.dig(:spread, :alignment_description),
            "summary" => result[:summary]
          }.merge(extra.to_h.deep_stringify_keys),
          axes: result[:axes],
          pool_query: result[:pool_query],
          phase_mapping: result[:phase_mapping].transform_keys(&:to_s),
          drawn_at: now,
          expires_at: now + 24.hours
        )

        result[:phase_mapping].each_with_index do |(phase, card), idx|
          axis = Array(result[:axes]).find { |a| a[:card_name] == card[:name] } || {}
          spread.cards.create!(
            position: idx,
            phase: phase.to_s,
            card_name: card[:name],
            card_type: axis[:card_type] || card[:card_type]&.to_s || "major",
            suit: axis[:suit] || card[:suit],
            reversed: card[:reversed] || false,
            axis_data: axis,
            phase_query: @dealer.axis_mapper.phase_query(result[:pool_query], phase)
          )
        end

        spread.reload
      end

      private

      def serialize_card(card)
        {
          name: card[:name],
          suit: card[:suit],
          rank: card[:rank],
          reversed: card[:reversed],
          upright_meanings: card[:upright_meanings],
          reversed_meanings: card[:reversed_meanings]
        }
      end
    end
  end
end
