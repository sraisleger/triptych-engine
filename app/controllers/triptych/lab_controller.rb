module Triptych
  # /trip/lab — styleset sandbox. Read-only; ?set=<key> picks the world.
  # See Triptych::Stylesets and docs/DESIGN_SYSTEM_REFERENCE.md.
  class LabController < ApplicationController
    def index
      render html: Triptych::Views::Lab.new(
        set: Triptych::Stylesets.fetch(params[:set]),
        sets: Triptych::Stylesets.all,
        spread: Triptych::Spread.for_listener(Triptych::Listener.default),
        reading: Triptych::SongReading.ordered.first
      ).render_in(view_context), layout: false
    end
  end
end
