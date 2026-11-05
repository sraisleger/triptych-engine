module Triptych
  class SessionsController < ApplicationController
    skip_forgery_protection only: [:reset, :switch_style]

    def create
      take = if params[:take_id]
        Triptych::Take.find(params[:take_id])
      elsif params[:archetype_key]
        work = Triptych::Work.find_by(archetype_key: params[:archetype_key])
        return render json: { error: "Work not found: #{params[:archetype_key]}" }, status: :not_found unless work

        work.takes.where(kind: "cover", segment_status: "ready")
          .includes(:style_cohort)
          .where.not(style_cohort_id: nil)
          .order(Arel.sql("RANDOM()"))
          .first || work.takes.where(segment_status: "ready").order(Arel.sql("RANDOM()")).first
      elsif params[:spread_id]
        spread = Triptych::Spread.find(params[:spread_id])
        select_initial_take_for(spread)
      else
        Triptych::Take.segmented.order(Arel.sql("RANDOM()")).first
      end

      return render json: { error: "No takes available" }, status: :not_found unless take

      session = Triptych::Session.create!(
        listener: current_listener,
        spread: params[:spread_id] ? Triptych::Spread.find(params[:spread_id]) : nil,
        current_take: take,
        stream_mode: "masters",
        state: "live",
        current_section_position: 0
      )

      # Enqueue segment rendering (async)
      Triptych::SegmentPumpJob.perform_later(session.id, 0)

      respond_to do |format|
        format.html { redirect_to Triptych::Engine.routes.url_helpers.stage_session_path(session) }
        format.json { render json: { session_id: session.id, take_id: take.id, stream_url: "/trip/sessions/#{session.id}/stream/playlist.m3u8" } }
      end
    end

    def show
      session = Triptych::Session.find(params[:id])
      take = session.current_take

      render json: {
        session_id: session.id,
        state: session.state,
        stream_mode: session.stream_mode,
        take: {
          id: take.id,
          med_entry_id: take.med_entry_id,
          bpm: take.bpm,
          duration: take.duration_seconds,
          segment_status: take.segment_status
        },
        sections: take.sections.ordered.map do |s|
          {
            position: s.position,
            kind: s.kind,
            start_time: s.start_time,
            end_time: s.end_time,
            vocal_present: s.vocal_present,
            confidence: s.confidence
          }
        end
      }
    end

    def stage
      session = Triptych::Session.includes(current_take: [:work, :sections]).find(params[:id])
      take = session.current_take
      return redirect_to root_path, alert: "No take assigned to this session" unless take

      # Ensure segments exist for this take (pump synchronously if missing)
      ensure_segments_pumped(session, take)

      # Find candidate seams: outgoing seams from this take's sections, top-rated
      section_ids = take.sections.pluck(:id)
      seams = Triptych::Seam
        .where(from_section_id: section_ids)
        .includes(to_section: [:take])
        .usable_or_better
        .top_rated
        .limit(8)
        .to_a

      # Compute the 4-slot deal
      candidates = Triptych::Recommend::Dealer.deal(session)

      render html: Triptych::Views::Stage.new(session: session, take: take, seams: seams, candidates: candidates).render_in(view_context), layout: false
    end

    def reset
      # Delete all sessions and spreads for the default listener
      listener = current_listener
      Triptych::Session.where(listener: listener).destroy_all
      Triptych::Spread.where(listener: listener).destroy_all

      respond_to do |format|
        format.html { redirect_to Triptych::Engine.routes.url_helpers.root_path, notice: "Draw reset. New spread will be dealt." }
        format.json { render json: { success: true, message: "Reset complete" } }
      end
    end

    def update
      session = Triptych::Session.find(params[:id])

      if params[:state]
        return render json: { error: "invalid state" }, status: :bad_request unless Triptych::Session::STATES.include?(params[:state])
        session.update!(state: params[:state])
      end

      if params[:stream_mode]
        session.update!(stream_mode: params[:stream_mode])
      end

      if params[:current_section_position]
        session.update!(current_section_position: params[:current_section_position])
      end

      render json: { session_id: session.id, state: session.state, stream_mode: session.stream_mode }
    end

    def styles
      session = Triptych::Session.find(params[:id])
      take = session.current_take
      return render json: { error: "No current take" }, status: :not_found unless take

      work = take.work
      return render json: { error: "Take has no work" }, status: :not_found unless work

      # Get all segmented covers for this work, grouped by style cohort
      covers = work.takes.where(kind: "cover", segment_status: "ready").includes(:style_cohort)
      by_cohort = covers.group_by { |t| t.style_cohort }.compact

      styles_data = by_cohort.map do |cohort, takes|
        {
          slug: cohort&.slug,
          name: cohort&.name,
          take_id: takes.first.id,
          take_count: takes.size,
          duration: takes.first.duration_seconds,
          is_current: takes.first.id == take.id
        }
      end.sort_by { |s| s[:slug] || "zzz" }

      render json: {
        work: { id: work.id, title: work.title, archetype_key: work.archetype_key },
        current_take_id: take.id,
        current_cohort: take.style_cohort&.slug,
        styles: styles_data
      }
    end

    def switch_style
      session = Triptych::Session.find(params[:id])
      take = session.current_take
      return render json: { error: "No current take" }, status: :not_found unless take

      work = take.work
      return render json: { error: "Take has no work" }, status: :not_found unless work

      cohort_slug = params[:style_slug]
      return render json: { error: "style_slug required" }, status: :bad_request unless cohort_slug

      cohort = Triptych::StyleCohort.find_by(slug: cohort_slug)
      return render json: { error: "Style cohort not found: #{cohort_slug}" }, status: :not_found unless cohort

      # Find a segmented cover in this cohort for the same work
      new_take = work.takes.where(kind: "cover", style_cohort_id: cohort.id, segment_status: "ready").first
      return render json: { error: "No segmented cover found for #{work.title} in style #{cohort_slug}" }, status: :not_found unless new_take

      # Preserve playhead position from client
      position = params[:position].to_f rescue 0

      session.update!(current_take: new_take, current_section_position: position)

      render json: {
        session_id: session.id,
        take_id: new_take.id,
        style_slug: cohort.slug,
        style_name: cohort.name,
        work_title: work.title,
        duration: new_take.duration_seconds,
        stream_url: "/trip/sessions/#{session.id}/stream/playlist.m3u8"
      }
    end

    def studio
      session = Triptych::Session.includes(current_take: [:work, :sections, :style_cohort]).find(params[:id])
      take = session.current_take
      return redirect_to Triptych::Engine.routes.url_helpers.root_path, alert: "No take assigned to this session" unless take

      ensure_segments_pumped(session, take)

      # Get all segmented covers for this work, grouped by style cohort
      work = take.work
      covers = work&.takes&.where(kind: "cover", segment_status: "ready")&.includes(:style_cohort)&.to_a || []
      by_cohort = covers.group_by { |t| t.style_cohort }.compact
      style_options = by_cohort.map do |cohort, takes|
        { cohort: cohort, takes: takes, is_current: takes.any? { |t| t.id == take.id } }
      end.sort_by { |s| s[:cohort]&.slug || "zzz" }

      # Get available songs (works with segmented covers in multiple styles)
      songs = Triptych::Work.joins(takes: :style_cohort)
        .where(triptych_takes: { kind: "cover", segment_status: "ready" })
        .distinct
        .map { |w| { id: w.id, title: w.title, archetype_key: w.archetype_key } }
        .sort_by { |s| s[:title] }

      render html: Triptych::Views::StyleStudio.new(
        session: session,
        take: take,
        style_options: style_options,
        songs: songs
      ).render_in(view_context), layout: false
    end

    # Create a triptych session from a Musicwall wall.
    # The wall's items (with catalog_id or source_url) are matched to Triptych::Take records
    # via med_entry_id, creating a playlist-style session that plays through the wall's tracks.
    def from_wall
      wall_id = params[:wall_id]
      return render json: { error: "wall_id required" }, status: :bad_request unless wall_id

      wall = Musicwall::Wall.find_by(id: wall_id)
      return render json: { error: "Wall not found: #{wall_id}" }, status: :not_found unless wall

      items = wall.wall_items.ordered.to_a
      return render json: { error: "Wall has no items" }, status: :bad_request if items.empty?

      # Match wall items to triptych takes by med_entry_id (catalog_id) or by file path
      takes = items.map do |item|
        if item.catalog_id.present?
          Triptych::Take.find_by(med_entry_id: item.catalog_id)
        elsif item.source_url.present?
          Triptych::Take.where(master_path: item.source_url).first
        end
      end.compact

      return render json: { error: "No matching takes found for wall items" }, status: :not_found if takes.empty?

      first_take = takes.first
      session = Triptych::Session.create!(
        listener: current_listener,
        current_take: first_take,
        stream_mode: "masters",
        state: "live",
        current_section_position: 0,
        wall_id: wall.id,
        wall_sequence_flow: wall.sequence_flow
      )

      Triptych::SegmentPumpJob.perform_later(session.id, 0)

      respond_to do |format|
        format.html { redirect_to Triptych::Engine.routes.url_helpers.stage_session_path(session) }
        format.json { render json: {
          session_id: session.id,
          take_id: first_take.id,
          wall_id: wall.id,
          matched_takes: takes.map(&:id),
          stream_url: "/trip/sessions/#{session.id}/stream/playlist.m3u8"
        } }
      end
    end

    private

    def current_listener
      Triptych::Listener.default
    end

    def ensure_segments_pumped(session, take)
      segmenter = Triptych::Render::Segmenter.new(take: take, mode: session.stream_mode.to_sym)
      return unless segmenter.stale?

      result = segmenter.call
      Rails.logger.info "[Triptych::SessionsController] Pumped #{result[:count]} segments for take ##{take.id}" if result[:count]
      Rails.logger.warn "[Triptych::SessionsController] Segment pump failed: #{result[:error]}" if result[:error]
    end

    def select_initial_take_for(spread)
      pool = spread.pool_query || {}
      scope = Triptych::Take.segmented.joins(:work)

      # Filter by works if specified
      if (works = pool["works"] || pool[:works]).present?
        scope = scope.where("triptych_works.title IN (?)", works)
      end

      # Filter by vocal requirement
      if pool["require_vocal"] || pool[:require_vocal]
        scope = scope.joins(:sections).where(triptych_sections: { vocal_present: true }).distinct
      end

      # Pick a random matching take, or fall back to any segmented take
      scope.order(Arel.sql("RANDOM()")).first || Triptych::Take.segmented.order(Arel.sql("RANDOM()")).first
    end
  end
end
