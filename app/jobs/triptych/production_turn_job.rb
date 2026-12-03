# frozen_string_literal: true

module Triptych
  # Executes a Co-Pilot ProductionTurn asynchronously on the single-concurrency
  # `:reaper_bridge` queue so two jobs never contend for Scythe's `owner.json`.
  class ProductionTurnJob < ApplicationJob
    queue_as :reaper_bridge

    def perform(session_id:, turn_id:, prompt:, controls: {})
      session = Triptych::Production::Session.active.find_by(id: session_id)
      return unless session

      turn = Triptych::Production::Turn.active.find_by(id: turn_id)
      Triptych::Production::TurnRunner.new(session: session).run!(
        prompt,
        assistant_turn: turn,
        controls: controls
      )
    end
  end
end
