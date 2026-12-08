# frozen_string_literal: true

module Triptych
  # /trip/tarot — the tarot player (LFB-402). Offers four cards from the
  # standard deck or an album deck; the chosen card anchors a spread (the
  # day's ritual spread, or a practice reading that never consumes the day);
  # each card then governs its stretch of a generated lane, filtered through
  # the listener's ratings. A full-track deal offers the next four moves.
  class TarotController < Triptych::ApplicationController
    DECKS = (["standard"] + Triptych::Divination::AlbumDeck.keys).freeze

    def show
      reading = requested_spread || daily_spread
      lane = generated_lane(reading)
      render html: Triptych::Views::TarotPlayer.new(
        deck: deck_key,
        deck_meta: Triptych::Divination::AlbumDeck.meta(deck_key),
        mode: requested_mode(reading),
        seed: offer_seed,
        offers: offers,
        reading: reading,
        daily_spread: daily_spread,
        generated_lane: lane,
        deal: lane ? deal_for(lane) : [],
        ratings: ratings_census,
        token: form_authenticity_token,
        notice: flash[:notice],
        alert: flash[:alert]
      ).render_in(view_context), layout: false
    end

    def draw
      mode = params[:mode].to_s == "practice" ? "practice" : "daily"
      if mode == "daily" && daily_spread
        redirect_to tarot_path(deck: deck_key, spread_id: daily_spread.id),
                    alert: "Today's spread is already drawn — draw a practice reading to explore further."
        return
      end

      album_card = album_card_param
      anchor = album_card ? album_card[:arcana] : params[:anchor].to_s
      if anchor.blank? || WritersRoom::Engines::Divination::TarotData.find_by_name(anchor).nil?
        redirect_to tarot_path(deck: deck_key, mode: mode, seed: params[:seed]), alert: "Choose one of the offered cards."
        return
      end

      result = dealer.draw(anchor, { changing_lines: [] })
      if result[:error]
        redirect_to tarot_path(deck: deck_key, mode: mode, seed: params[:seed]), alert: result[:error]
        return
      end

      spread = Triptych::Divination::SpreadRecorder.new(dealer: dealer).call(
        result,
        listener: listener,
        mode: mode,
        anchor_name: anchor,
        extra: {
          deck: deck_key,
          offer_seed: params[:seed].to_s,
          album_card: album_card&.except(:deck)
        }.compact
      )
      redirect_to tarot_path(deck: deck_key, spread_id: spread.id),
                  notice: mode == "daily" ? "Today's spread is drawn." : "Practice reading drawn."
    end

    def create_playlist
      spread = Triptych::Spread.find_by(id: params[:spread_id])
      unless spread
        redirect_to tarot_path(deck: deck_key), alert: "That reading no longer exists."
        return
      end

      overlay = honor_ratings? ? Triptych::Divination::RatingsOverlay.from_feedback : nil
      result = Triptych::Divination::TarotPlaylist.new(
        spread: spread,
        profiles: profile_pool,
        overlay: overlay,
        song_key: spread.spread_data.dig("album_card", "song_key"),
        limit: params[:limit].presence || Triptych::Divination::TarotPlaylist::DEFAULT_LIMIT
      ).call

      if result[:tracks].empty?
        redirect_to tarot_path(deck: spread_deck(spread), spread_id: spread.id),
                    alert: "No acoustically profiled tracks are available for this reading."
        return
      end

      lane = materialize_lane!(spread, result, overlay.present?)
      spread.update!(spread_data: spread.spread_data.merge("lane_id" => lane.id))
      redirect_to tarot_path(deck: spread_deck(spread), spread_id: spread.id, lane_id: lane.id),
                  notice: playlist_notice(result)
    end

    def deal
      lane = Triptych::Playlists::Lane.active.find_by(id: params[:lane_id])
      profile = AudioProfiler::AudioProfile.find_by(id: params[:audio_profile_id])
      unless lane && profile
        redirect_to tarot_path(deck: deck_key), alert: "That deal is no longer available."
        return
      end

      role = Triptych::Recommend::TrackDealer::ROLES.include?(params[:role]) ? params[:role] : nil
      lane.add_item!(
        file_path: profile.file_path,
        audio_profile_id: profile.id,
        snapshot: Triptych::Divination::PlaylistLane.snapshot_for(profile, deal_role: role, reason: "dealt #{role}")
      )
      redirect_to tarot_path(deck: deck_key, spread_id: params[:spread_id], lane_id: lane.id, anchor: "deal"),
                  notice: "#{profile.title} added to #{lane.name}#{role ? " (#{role})" : ''}."
    end

    private

    def listener
      @listener ||= Triptych::Listener.default
    end

    def dealer
      @dealer ||= Triptych::Divination::Dealer.new
    end

    def deck_key
      @deck_key ||= DECKS.include?(params[:deck].to_s) ? params[:deck].to_s : "standard"
    end

    def daily_spread
      return @daily_spread if defined?(@daily_spread)

      @daily_spread = Triptych::Spread.for_listener(listener)
    end

    def requested_spread
      return nil if params[:spread_id].blank? || params[:new].present?

      Triptych::Spread.find_by(id: params[:spread_id])
    end

    def requested_mode(reading)
      return reading.mode if reading && params[:new].blank?
      return "practice" if params[:mode].to_s == "practice" || daily_spread

      "daily"
    end

    # Daily offers are stable for the day (and deck); practice offers carry a
    # seed in the URL so the four faces survive a reload until redrawn.
    def offer_seed
      @offer_seed ||= if params[:seed].present?
        params[:seed].to_i
      elsif requested_mode(nil) == "daily"
        Date.current.jd * 10 + DECKS.index(deck_key)
      else
        Random.new_seed % 1_000_000
      end
    end

    def offers
      rng = Random.new(offer_seed)
      if deck_key == "standard"
        WritersRoom::Engines::Divination::TarotData.major_arcana.sample(4, random: rng).map do |card|
          { name: card[:name], arcana: card[:name], image: Triptych::Divination::CardArt.standard_path(card, reversed: false),
            keywords: Array(card[:keywords]).first(4), correspondence: "major arcana" }
        end
      else
        Triptych::Divination::AlbumDeck.cards(deck_key).sample(4, random: rng)
      end
    end

    def album_card_param
      return nil if params[:album_card].blank? || !Triptych::Divination::AlbumDeck.deck?(deck_key)

      Triptych::Divination::AlbumDeck.find(deck_key, params[:album_card])
    end

    def spread_deck(spread)
      deck = spread.spread_data["deck"].to_s
      DECKS.include?(deck) ? deck : "standard"
    end

    def generated_lane(reading)
      id = params[:lane_id].presence || reading&.spread_data&.dig("lane_id")
      return nil if id.blank?

      Triptych::Playlists::Lane.active.find_by(id: id)
    end

    def deal_for(lane)
      Triptych::Recommend::TrackDealer.new(
        lane: lane,
        profiles: profile_pool,
        overlay: Triptych::Divination::RatingsOverlay.from_feedback
      ).call
    end

    def ratings_census
      ratings = Triptych::Feedback::Favorites.latest_by_song.values
      { favs: ratings.count { |row| row[:rating] == "fav" }, downs: ratings.count { |row| row[:rating] == "down" } }
    rescue StandardError
      { favs: 0, downs: 0 }
    end

    def honor_ratings?
      params[:ratings].to_s != "0"
    end

    def profile_pool
      @profile_pool ||= AudioProfiler::AudioProfile.where.not(acoustic_data: nil).order(:title).to_a
    end

    def materialize_lane!(spread, result, overlay_used)
      album_card = spread.spread_data["album_card"]
      Triptych::Divination::PlaylistLane.new.call(
        name: lane_name(spread, album_card),
        tracks: result[:tracks],
        provenance: {
          origin: "tarot_player",
          generated_at: Time.current.iso8601,
          spread_id: spread.id,
          reading_mode: spread.mode,
          deck: spread_deck(spread),
          album_card: album_card,
          anchor_card: spread.anchor_card_name,
          spread: {
            template_name: spread.template_name,
            alignment: spread.alignment,
            alignment_description: spread.spread_data["alignment_description"],
            phases: spread.phases,
            summary: spread.spread_data["summary"],
            cards: spread.phase_cards.map do |card|
              { name: card.card_name, phase: card.phase, suit: card.suit, reversed: card.reversed? }
            end
          },
          phase_allocation: result[:phases],
          locked_song: result[:locked_song],
          ratings_overlay: result[:summary].merge("honored" => overlay_used),
          axes: spread.axes,
          pool_query: spread.pool_query,
          trackset_count: result[:tracks].size
        }
      )
    end

    def lane_name(spread, album_card)
      cards = spread.phase_cards
      arc = [cards.first&.card_name, cards.last&.card_name].compact.uniq.join(" → ")
      if album_card.present?
        "#{album_card['album']} Deck · #{album_card['name']} · #{arc}"
      else
        "Tarot · #{arc}"
      end
    end

    def playlist_notice(result)
      summary = result[:summary]
      parts = ["Tarot playlist ready — #{result[:tracks].size} tracks across #{result[:phases].size} cards."]
      parts << "Song card locked: #{result.dig(:locked_song, 'title')}." if result[:locked_song]
      if summary["active"]
        parts << "Ratings: #{summary['locked']} fav locked, #{summary['dropped']} dropped, #{summary['filled']} filled."
      end
      parts.join(" ")
    end
  end
end
