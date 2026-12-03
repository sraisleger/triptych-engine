# frozen_string_literal: true

module Triptych
  # Streams live Co-Pilot turn progress, REAPER diffs, and tool-call traces
  # to the `/trip/production` split-pane UI.
  class ProductionChannel < ApplicationCable::Channel::Base
    def subscribed
      session = Triptych::Production::Session.active.find_by(id: params[:id])
      if session
        stream_for session
      else
        reject
      end
    end
  end
end
