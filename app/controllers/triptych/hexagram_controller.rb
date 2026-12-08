# frozen_string_literal: true

module Triptych
  # /trip/hexagram — the I Ching player. A cast chooses the tarot spread
  # template through hexagram_state; Dealer's profile-backed resolver turns the
  # resulting axes into a normal radio playlist.
  class HexagramController < Triptych::ApplicationController
    def show
      render html: Triptych::Views::HexagramPlayer.new(
        cast: current_cast.call,
        anchor_options: anchor_options,
        anchor_card: anchor_card,
        token: form_authenticity_token,
        generated_lane: generated_lane,
        notice: flash[:notice],
        alert: flash[:alert]
      ).render_in(view_context), layout: false
    end

    def create_playlist
      cast = current_cast.call
      reading = dealer.full_reading(anchor_card, cast[:state])

      if reading[:error]
        redirect_to hexagram_path(request_params), alert: reading[:error]
        return
      end

      tracks = Array(reading[:trackset])
      if tracks.empty?
        redirect_to hexagram_path(request_params), alert: "No acoustically profiled tracks are available for this cast."
        return
      end

      lane = materialize_lane!(reading, cast)
      redirect_to hexagram_path(request_params.merge(lane_id: lane.id)),
                  notice: "Hexagram playlist ready — open the wireless to hear it."
    end

    private

    def current_cast
      if params[:cast].present?
        Triptych::Divination::HexagramCast.random
      else
        Triptych::Divination::HexagramCast.new(
          seq: params[:seq],
          changing_lines: requested_changing_lines
        )
      end
    end

    def requested_changing_lines
      raw = params[:changing_lines].presence || params[:changing]
      raw.is_a?(String) ? raw.split(",") : Array(raw)
    end

    def anchor_options
      names = dealer_for_offers.offer_cards(4).map { |card| card[:name] }
      names.unshift(anchor_card) if anchor_card.present? && names.exclude?(anchor_card)
      names.presence || ["The Fool"]
    end

    def anchor_card
      @anchor_card ||= params[:anchor_card].presence || "The Fool"
    end

    def dealer_for_offers
      @dealer_for_offers ||= Triptych::Divination::Dealer.new
    end

    def dealer
      @dealer ||= Triptych::Divination::Dealer.new(trackset_resolver: resolver)
    end

    def resolver
      @resolver ||= begin
        profiles = AudioProfiler::AudioProfile.where.not(acoustic_data: nil).order(:title).to_a
        limit = (params[:limit].presence || Triptych::Divination::AudioProfileResolver::DEFAULT_LIMIT).to_i.clamp(6, 16)
        if honor_ratings?
          Triptych::Divination::RatingsOverlay::Resolver.new(
            overlay: Triptych::Divination::RatingsOverlay.from_feedback, profiles: profiles, limit: limit
          )
        else
          Triptych::Divination::AudioProfileResolver.new(profiles: profiles, limit: limit)
        end
      end
    end

    def honor_ratings?
      params[:ratings].to_s != "0"
    end

    def overlay_summary
      return { "honored" => false } unless resolver.respond_to?(:summary)

      resolver.summary.merge("honored" => true)
    end

    def generated_lane
      return nil if params[:lane_id].blank?

      Triptych::Playlists::Lane.active.find_by(id: params[:lane_id])
    end

    def materialize_lane!(reading, cast)
      primary = cast[:primary]
      transformed = cast[:transformed]
      Triptych::Divination::PlaylistLane.new.call(
        name: lane_name(cast),
        tracks: reading[:trackset],
        provenance: {
          origin: "hexagram_player",
          generated_at: Time.current.iso8601,
          anchor_card: anchor_card,
          hexagram: {
            seq: primary[:seq],
            name: primary[:name],
            signature: primary[:signature],
            trigram_above: primary[:trigram_above],
            trigram_below: primary[:trigram_below],
            changing_lines: cast[:changing_lines],
            transformed_seq: transformed[:seq],
            transformed_name: transformed[:name]
          },
          spread: spread_snapshot(reading),
          axes: reading[:axes],
          pool_query: reading[:pool_query],
          trackset_count: reading[:trackset_count],
          ratings_overlay: overlay_summary
        }
      )
    end

    def spread_snapshot(reading)
      {
        template_name: reading.dig(:template, :name),
        template_description: reading.dig(:template, :description),
        alignment: reading[:alignment].to_s,
        phases: Array(reading.dig(:spread, :phases)).map(&:to_s),
        summary: reading[:summary],
        cards: Array(reading.dig(:spread, :all_cards)).map do |card|
          {
            name: card[:name],
            suit: card[:suit],
            rank: card[:rank],
            reversed: card[:reversed]
          }
        end
      }
    end

    def lane_name(cast)
      primary = cast[:primary]
      transformed = cast[:transformed]
      suffix = transformed[:seq] == primary[:seq] ? "" : " → #{transformed[:seq]}"
      "Hexagram #{primary[:seq]}#{suffix} · #{primary[:name]}"
    end

    def request_params
      {
        seq: params[:seq],
        changing: requested_changing_lines,
        anchor_card: anchor_card
      }
    end
  end
end
