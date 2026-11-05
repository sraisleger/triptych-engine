module Triptych
  class DealsController < ApplicationController
    def show
      session = Triptych::Session.find(params[:id])
      candidates = Triptych::Recommend::Dealer.deal(session)

      render html: Triptych::Panel::Deal.new(candidates: candidates, session: session).render_in(view_context), layout: false
    end
  end
end
