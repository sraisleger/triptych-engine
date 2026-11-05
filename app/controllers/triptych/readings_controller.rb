module Triptych
  class ReadingsController < ApplicationController
    def index
      readings = Triptych::SongReading.includes(:work).ordered
      render html: Triptych::Views::Readings.new(readings: readings).render_in(view_context), layout: false
    end
  end
end
