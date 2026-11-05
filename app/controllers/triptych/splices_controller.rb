module Triptych
  class SplicesController < ApplicationController
    def create
      session = Triptych::Session.find(params[:id])
      seam = Triptych::Seam.find(params[:seam_id])
      quantize = params[:quantize] || "section"

      result = Triptych::Splice::Scheduler.schedule(
        session: session,
        seam: seam,
        quantize: quantize
      )

      if result[:error]
        render json: result, status: :unprocessable_entity
      else
        # Fire Backbeat splice event
        if defined?(Backbeat)
          bridge = Backbeat::SessionBridge.for(session)
          bridge.on_splice(seam: seam)
        end

        render json: result.merge(
          deal_html: Triptych::Panel::Deal.new(
            candidates: Triptych::Recommend::Dealer.deal(session),
            session: session
          ).render_in(view_context),
          past_html: Triptych::Panel::Past.new(session: session).render_in(view_context),
          ribbon_html: Triptych::Views::CutRibbon.new(session: session).render_in(view_context)
        )
      end
    end

    def destroy
      session = Triptych::Session.find(params[:id])
      result = Triptych::Splice::Scheduler.new(session:, seam: nil, quantize: "section").cancel

      render json: result.merge(
        deal_html: Triptych::Panel::Deal.new(
          candidates: Triptych::Recommend::Dealer.deal(session),
          session: session
        ).render_in(view_context),
        past_html: Triptych::Panel::Past.new(session: session).render_in(view_context),
        ribbon_html: Triptych::Views::CutRibbon.new(session: session).render_in(view_context)
      )
    end
  end
end
