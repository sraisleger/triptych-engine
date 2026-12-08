# frozen_string_literal: true

module Triptych
  # RadioController — the tombstone wireless. Loads active playlist lanes
  # with items for band/station playback.
  class RadioController < Triptych::ApplicationController
    def show
      lanes = Triptych::Playlists::Lane.active.ordered.select { |l| l.items.any? || true }
      render html: Triptych::Views::RadioPlayer.new(
        lanes: lanes,
        token: form_authenticity_token,
        schedules: lanes.index_by(&:id).transform_values { |l| Triptych::Radio::Schedule.for(l) },
        visuals: params[:visuals] == "1"

      ).render_in(view_context), layout: false
    end

    # GET /trip/radio/tuning_static — the reference static bed decoded by the
    # player's Web Audio transition graph. Resolution lives in TuningStatic so
    # operators can replace the development copy without touching the engine.
    def tuning_static
      path = Triptych::Radio::TuningStatic.path
      return head :not_found unless path

      response.headers["Cache-Control"] = "public, max-age=86400"
      send_file path,
        type: "audio/mpeg",
        filename: "radio-tuning-static.mp3",
        disposition: "inline"
    end
  end
end
