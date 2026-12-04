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
        schedules: lanes.index_by(&:id).transform_values { |l| Triptych::Radio::Schedule.for(l) }
      ).render_in(view_context), layout: false
    end
  end
end
