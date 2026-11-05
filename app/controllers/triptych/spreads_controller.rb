module Triptych
  class SpreadsController < ApplicationController
    before_action :set_dealer

    def show
      @spread = current_spread
      respond_to do |format|
        format.html do
          render html: Triptych::Views::Spreads::Show.new(spread: @spread, dealer: @dealer).render_in(view_context), layout: false
        end
        format.turbo_stream do
          render Triptych::Views::Spreads::Show.new(spread: @spread, dealer: @dealer)
        end
        format.json { render json: spread_json }
      end
    end

    def offer
      cards = @dealer.offer_cards(4)
      render json: cards
    end

    def draw
      if @dealer.can_draw? && current_spread.nil?
        card_name = params[:card_name]
        if card_name.blank?
          render json: { error: 'Card name required' }, status: :bad_request
          return
        end

        result = @dealer.draw(card_name, hexagram_state)

        if result[:error]
          render json: { error: result[:error] }, status: :unprocessable_entity
          return
        end

        @spread = persist_spread(result)
        render json: spread_json, status: :created
      else
        render json: {
          error: 'Cannot draw — cooldown active or spread exists',
          time_until_next: @dealer.time_until_next
        }, status: :forbidden
      end
    end

    private

    def set_dealer
      @dealer = Triptych::Divination::Dealer.new
    end

    def current_spread
      return @current_spread if defined?(@current_spread)
      @current_spread = Triptych::Spread.for_listener(current_listener)
    end

    def current_listener
      Triptych::Listener.default
    end

    def hexagram_state
      params[:hexagram_state] || { changing_lines: 0 }
    end

    def persist_spread(result)
      spread = Triptych::Spread.create!(
        listener: current_listener,
        anchor_card_name: result[:anchor_card]&.dig(:card_name) || params[:card_name],
        alignment: result[:alignment].to_s,
        template_name: result[:template][:name],
        spread_data: {
          phases: result[:spread][:phases].map(&:to_s),
          all_cards: result[:spread][:all_cards].map { |c| serialize_card(c) },
          alignment: result[:alignment].to_s,
          summary: result[:summary]
        },
        axes: result[:axes],
        pool_query: result[:pool_query],
        phase_mapping: result[:phase_mapping].transform_keys(&:to_s),
        drawn_at: Time.current,
        expires_at: Time.current + 24.hours
      )

      result[:phase_mapping].each_with_index do |(phase, card), idx|
        axis = result[:axes].find { |a| a[:card_name] == card[:name] } || {}
        phase_q = @dealer.axis_mapper.phase_query(result[:pool_query], phase)
        spread.cards.create!(
          position: idx,
          phase: phase.to_s,
          card_name: card[:name],
          card_type: axis[:card_type] || 'major',
          suit: axis[:suit],
          reversed: card[:reversed] || false,
          axis_data: axis,
          phase_query: phase_q
        )
      end

      spread.reload
    end

    def spread_json
      return nil unless @spread
      {
        id: @spread.id,
        anchor_card: @spread.anchor_card_name,
        alignment: @spread.alignment,
        template: @spread.template_name,
        phases: @spread.phases,
        cards: @spread.phase_cards.map { |c| serialize_persisted_card(c) },
        pool_query: @spread.pool_query,
        drawn_at: @spread.drawn_at,
        expires_at: @spread.expires_at
      }
    end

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

    def serialize_persisted_card(card)
      {
        position: card.position,
        phase: card.phase,
        name: card.card_name,
        type: card.card_type,
        suit: card.suit,
        reversed: card.reversed?,
        axis: card.axis
      }
    end
  end
end
