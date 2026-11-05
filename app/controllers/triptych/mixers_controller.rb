module Triptych
  class MixersController < ApplicationController
    skip_forgery_protection only: :update

    def show
      session = Triptych::Session.find(params[:id])
      take = session.current_take
      render html: Triptych::Views::MixerDrawer.new(take: take, session: session).render_in(view_context), layout: false
    end

    def update
      session = Triptych::Session.find(params[:id])
      gains = params[:gains] || {}

      session.update!(mixer_state: gains)

      take = session.current_take
      if take && take.stems.any?
        result = Triptych::Render::StemMixer.multitrack_mix(take: take, gains: gains)
        render json: { applied: true, path: result[:path], cached: result[:cached] }
      else
        render json: { applied: false, error: "no stems available" }
      end
    end
  end
end
