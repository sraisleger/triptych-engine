module Triptych
  class Ops::SeamsController < ApplicationController
    def index
      @seams = Triptych::Seam
        .includes(from_section: :take, to_section: :take)
        .order(Arel.sql("COALESCE(rating, score) DESC"))
        .limit(50)

      render html: Triptych::Ops::SeamsIndex.new(seams: @seams, params: params).render_in(view_context), layout: false
    end

    def show
      @seam = Triptych::Seam.includes(from_section: :take, to_section: :take).find(params[:id])
      render html: Triptych::Ops::SeamsShow.new(seam: @seam).render_in(view_context), layout: false
    end
  end
end
