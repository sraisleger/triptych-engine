# frozen_string_literal: true

module Triptych
  # /trip/macro — Macrocosm. Lightweight natal-symbolic playlist generation.
  class MacrocosmController < Triptych::ApplicationController
    def show
      date = requested_date
      result = birth_date ? trackset_for(date) : nil
      render html: Triptych::Views::MacrocosmPlayer.new(
        birth_date: birth_date,
        date: date,
        result: result,
        chart: (birth_date ? chart_for(date) : nil),
        token: form_authenticity_token,
        generated_lane: generated_lane,
        notice: flash[:notice],
        alert: flash[:alert]
      ).render_in(view_context), layout: false
    end

    def create_lane
      unless birth_date
        redirect_to macrocosm_path, alert: "Choose a birth date before generating a Macrocosm playlist."
        return
      end

      date = requested_date
      result = trackset_for(date)
      if result[:selections].empty?
        redirect_to macrocosm_path(date: date.iso8601, birth_date: birth_date.iso8601), alert: "No acoustically profiled tracks are available for Macrocosm."
        return
      end

      lane = materialize_lane!(result, date)
      redirect_to macrocosm_path(date: date.iso8601, birth_date: birth_date.iso8601, lane_id: lane.id),
                  notice: "Macrocosm playlist ready — open the wireless to hear it."
    end

    private

    def requested_date
      Date.parse(params[:date].to_s)
    rescue ArgumentError, TypeError
      Date.current
    end

    def birth_date
      return nil if params[:birth_date].blank?

      Date.parse(params[:birth_date].to_s)
    rescue ArgumentError, TypeError
      nil
    end

    def trackset_for(date)
      Triptych::Divination::CosmologicalTrackset.new(
        timewave_zero_date: birth_date,
        date: date,
        profiles: profile_pool,
        limit: params[:limit].presence || Triptych::Divination::CosmologicalTrackset::DEFAULT_LIMIT,
        overlay: (params[:ratings].to_s == "0" ? nil : Triptych::Divination::RatingsOverlay.from_feedback)
      ).call.tap do |result|
        natal = Triptych::Divination::NatalReading.call(birth_date: birth_date, date: date)
        result[:reading] = result[:reading].merge(natal.slice(:natal))
      end
    end

    def chart_for(date)
      Triptych::Divination::TimewaveSeries.call(
        zero_date: birth_date,
        center_date: date,
        span_days: params[:span].presence || Triptych::Divination::TimewaveSeries::DEFAULT_SPAN_DAYS
      )
    end

    def profile_pool
      AudioProfiler::AudioProfile.where.not(acoustic_data: nil).order(:title).to_a
    end

    def generated_lane
      return nil if params[:lane_id].blank?

      Triptych::Playlists::Lane.active.find_by(id: params[:lane_id])
    end

    def materialize_lane!(result, date)
      reading = result[:reading]
      resonance = Triptych::Divination::ResonanceNarrative.new(reading: reading, axes: result[:axes], date: date).call
      tracks = result[:selections].map do |selection|
        selection.merge(snapshot: snapshot_for(selection[:profile], selection))
      end

      Triptych::Divination::PlaylistLane.new.call(
        name: lane_name(date),
        tracks: tracks,
        provenance: {
          "origin" => "macrocosm",
          "birth_date" => birth_date.iso8601,
          "reading_date" => date.iso8601,
          "generated_at" => Time.current.iso8601,
          "axes" => result[:axes].transform_keys(&:to_s),
          "novelty_hexagram" => reading[:novelty_hexagram],
          "natal" => reading[:natal],
          "astrological_age" => reading.dig(:macro, :astrological_age),
          "season" => reading.dig(:moderate, :season).to_s,
          "resonance_interpretation" => resonance[:interpretation],
          "resonance_backstory" => resonance[:playlist_backstory],
          "historical_anchor_year" => reading.dig(:historical_resonance, :anchor_year),
          "historical_event_count" => reading.dig(:historical_resonance, :event_count),
          "ratings_overlay" => result[:overlay]
        }
      )
    end

    def lane_name(date)
      "Macrocosm #{birth_date.strftime('%Y-%m-%d')} → #{date.strftime('%Y-%m-%d')} (KTMC)"
    end

    def snapshot_for(profile, selection)
      acoustic = profile.acoustic_data.to_h
      semantic = profile.semantic_data.to_h
      {
        "title" => selection[:title],
        "duration_sec" => acoustic["duration_sec"],
        "bpm" => acoustic["bpm"],
        "time_signature" => acoustic["time_signature"],
        "key" => acoustic["key"],
        "energy" => acoustic["energy"],
        "genres" => Array(semantic["primary_genres"]).first(3),
        "moods" => Array(semantic["moods"]).first(4),
        "vocal_gender" => semantic.dig("vocal_profile", "gender"),
        "vocal_register" => semantic.dig("vocal_profile", "register"),
        "vocal_character" => semantic.dig("vocal_profile", "character"),
        "almanac_score" => selection[:score],
        "almanac_reason" => selection[:reason],
        "overlay" => selection[:overlay]
      }.compact
    end
  end
end
