module Triptych
  class CutsController < ApplicationController
    skip_forgery_protection only: :publish

    def index
      page = (params[:page] || 1).to_i
      per_page = 50
      offset = (page - 1) * per_page

      @cuts = Triptych::Cut
        .includes(:session)
        .order(created_at: :desc)
        .offset(offset)
        .limit(per_page)

      render html: Triptych::Views::CutsIndex.new(cuts: @cuts).render_in(view_context), layout: false
    end

    def show
      @cut = Triptych::Cut.includes(cut_events: [:take, :seam]).find(params[:id])
      render html: Triptych::Views::CutsShow.new(cut: @cut).render_in(view_context), layout: false
    end

    def finalize
      session = Triptych::Session.find(params[:session_id])
      result = Triptych::Cuts::CutRibbon.finalize(session)

      if result[:error]
        render json: result, status: :unprocessable_entity
      else
        render json: result
      end
    end

    def download
      cut = Triptych::Cut.find(params[:id])
      return head :not_found unless cut.ready? && cut.render_path && File.exist?(cut.render_path)

      send_file cut.render_path,
        filename: "#{cut.slug}.flac",
        type: "audio/flac",
        disposition: "attachment"
    end

    def fork
      parent = Triptych::Cut.find(params[:id])
      session = parent.session

      new_cut = Triptych::Cut.create!(
        session: session,
        forked_from: parent,
        slug: "#{parent.slug}-fork-#{Time.current.to_i}",
        edl: parent.edl
      )

      # Copy cut events
      parent.cut_events.ordered.each do |event|
        new_cut.cut_events.create!(
          position: event.position,
          kind: event.kind,
          seam_id: event.seam_id,
          take_id: event.take_id,
          section_position: event.section_position,
          cut_time: event.cut_time,
          payload: event.payload
        )
      end

      render json: { cut_id: new_cut.id, slug: new_cut.slug, forked_from: parent.id }
    end

    def waveform
      cut = Triptych::Cut.find(params[:id])
      return head :not_found unless cut.waveform_path && File.exist?(cut.waveform_path)

      send_file cut.waveform_path,
        type: "image/png",
        disposition: "inline"
    end

    def publish
      cut = Triptych::Cut.find(params[:id])
      result = cut.publish_to_blish

      if result[:success]
        render json: { success: true, export_dir: result[:export_dir] }
      else
        render json: { success: false, error: result[:error] }, status: :unprocessable_entity
      end
    end
  end
end
