module Triptych
  class Ops::TakesController < ApplicationController
    def index
      takes = Triptych::Take
        .includes(:work, :sections)
        .order(:segment_status, :created_at)

      if params[:status].present?
        takes = takes.where(segment_status: params[:status])
      end

      if params[:work_id].present?
        takes = takes.where(work_id: params[:work_id])
      end

      stats = {
        total: Triptych::Take.count,
        ready: Triptych::Take.where(segment_status: "ready").count,
        pending: Triptych::Take.where(segment_status: "pending").count,
        failed: Triptych::Take.where(segment_status: "failed").count,
        sections: Triptych::Section.count
      }

      render html: Triptych::Ops::TakesIndex.new(takes: takes.limit(100), stats: stats, params: params.to_unsafe_h).render_in(view_context), layout: false
    end

    def show
      take = Triptych::Take.includes(:work, :sections, :stems).find(params[:id])
      sections = take.sections.ordered
      render html: Triptych::Ops::TakesShow.new(take: take, sections: sections).render_in(view_context), layout: false
    end
  end
end
