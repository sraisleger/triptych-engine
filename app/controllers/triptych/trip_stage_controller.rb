# frozen_string_literal: true

module Triptych
  # /trip/stage — the triptych art media player. Front-end cap over the open
  # playlist system: three album presets, one generated lane, plus the
  # listener's private favorites. ?set=<key> picks the initial styleset
  # (switchable live); ?lane_id= picks which generated lane fills "custom".
  class TripStageController < Triptych::ApplicationController
    def show
      lineup = Triptych::StageLineup.new(custom_id: params[:lane_id])
      render html: Triptych::Views::TripStage.new(
        slots: lineup.slots,
        sets: Triptych::Stylesets.all,
        set: params[:set].present? ? Triptych::Stylesets.fetch(params[:set]) : nil,
        token: form_authenticity_token,
        gate: params[:lane_id].blank?
      ).render_in(view_context), layout: false
    end
  end
end
