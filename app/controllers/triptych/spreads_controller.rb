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
      Triptych::Divination::SpreadRecorder.new(dealer: @dealer).call(
        result, listener: current_listener, mode: "daily", anchor_name: params[:card_name]
      )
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
