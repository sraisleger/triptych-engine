module Triptych
  class AlbumsController < ApplicationController
    # Album CRUD + variant resolution report + playback wiring
    # (spec §5.2–5.4). Byte serving stays on the untouched StreamsController —
    # only the album manifest endpoint lives here.

    # GET /trip/albums — the record shelf (Phase 4). HTML renders the shelf
    # view; .json keeps the Phase 1 API shape.
    def index
      albums = Triptych::Album.live.order(:id)
      respond_to do |format|
        format.html do
          render html: Triptych::Views::AlbumsIndex.new(
            albums: albums, token: form_authenticity_token,
            notice: flash[:notice], alert: flash[:alert]
          ).render_in(view_context), layout: false
        end
        format.json { render json: albums.as_json(only: %i[id slug title state]) }
      end
    end

    # GET /trip/albums/:id — the album stage (Phase 2 basic transport)
    def show
      album = Triptych::Album.includes(:tracks, :variants).find(params[:id])
      session = ensure_album_session(album)
      return redirect_to("/trip/albums", alert: "Album has no playable tracks yet") unless session

      composer = Triptych::Playlist::AlbumComposer.new(session: session)
      render html: Triptych::Views::AlbumStage.new(
        album: album, session: session,
        track_map: composer.track_map,
        stream_url: album_stream_url(album, session)
      ).render_in(view_context), layout: false
    end

    # POST /trip/albums — the AlbumMaker HTML form (params[:album][title] +
    # positions/overrides/variants maps) or the Phase 1 JSON API shape.
    def create
      return create_from_json unless params[:album].present?

      album = Triptych::Album.new
      apply_form(album)
      redirect_to "/trip/albums/#{album.id}", notice: "Album created — press play"
    rescue ArgumentError, ActiveRecord::RecordInvalid => e
      render_maker(album: album, report: nil, error: e.message)
    end

    # GET /trip/albums/new — the maker, empty.
    def new
      render_maker(album: nil, report: nil, error: flash[:alert])
    end

    # GET /trip/albums/:id/edit — the maker, prefilled, with the honest
    # per-track × variant resolution badges (spec §5.6).
    def edit
      album = Triptych::Album.find(params[:id])
      render_maker(album: album, report: Triptych::Albums::VariantResolver.report(album), error: flash[:alert])
    end

    # PATCH /trip/albums/:id — replace tracks/variants transactionally
    # (FormApply); variants update in place by key so session FKs stay valid.
    def update
      album = Triptych::Album.find(params[:id])
      apply_form(album)
      redirect_to "/trip/albums/#{album.id}", notice: "Album updated"
    rescue ActiveRecord::RecordNotFound
      redirect_to "/trip/albums", alert: "Album not found"
    rescue ArgumentError, ActiveRecord::RecordInvalid => e
      album.reload
      render_maker(album: album, report: Triptych::Albums::VariantResolver.report(album), error: e.message)
    end

    # PATCH /trip/albums/:id/archive — the shelf's honest delete: archived
    # albums leave the shelf (Album.live) but stay queryable.
    def archive
      album = Triptych::Album.find(params[:id])
      album.update!(state: "archived")
      redirect_to "/trip/albums", notice: "Archived #{album.title}"
    rescue ActiveRecord::RecordNotFound
      redirect_to "/trip/albums", alert: "Album not found"
    end

    def variants
      album = Triptych::Album.find(params[:id])
      render json: Triptych::Albums::VariantResolver.report(album)
    end

    # POST /trip/albums/:id/start — create/reuse the playback Session for
    # this album (spec §5.2). Sets current_take to the first playable track's
    # resolved take and enqueues renders for any resolved take that is not
    # segment-ready yet (TakeRenderJob is idempotent).
    def start
      album = Triptych::Album.find(params[:id])
      session = ensure_album_session(album)
      return render json: { error: "Album has no playable tracks yet" }, status: :conflict unless session

      composer = Triptych::Playlist::AlbumComposer.new(session: session)
      render json: {
        session_id: session.id,
        variant_key: session.album_variant&.key,
        variant_name: session.album_variant&.name,
        stream_url: album_stream_url(album, session),
        track_map: composer.track_map,
        complete: composer.complete?
      }
    end

    # GET /trip/albums/:id/playlist.m3u8 — flat album VOD manifest. Segment and
    # init URLs inside point at the incumbent session stream endpoints, so
    # StreamsController serves every byte unchanged.
    def playlist
      album = Triptych::Album.find(params[:id])
      session = Triptych::Session.find(params[:session_id])
      return head :not_found unless session.album_id == album.id

      m3u8 = Triptych::Playlist::AlbumComposer.new(session: session).call
      response.headers["Content-Type"] = "application/vnd.apple.mpegurl"
      response.headers["Cache-Control"] = "no-cache, no-store, must-revalidate"
      render plain: m3u8
    end

    # PATCH /trip/albums/:id/switch_variant — spec §5.5. Client sends its
    # current (track_position, offset); server flips the session's variant,
    # recomputes the playlist, pumps newly-resolved takes, and returns the new
    # stream URL + track map + clamped resume position + pending flag. Offset
    # clamp: if the offset lands within 1s of the new take's end (covers vary
    # in duration), resume advances to the next playable track instead.
    def switch_variant
      album = Triptych::Album.find(params[:id])
      session = Triptych::Session.where(listener: current_listener, album_id: album.id)
                                 .where(state: "live").order(:id).last
      return render json: { error: "No live album session — call start first" }, status: :conflict unless session

      variant = album.variants.find_by(key: params[:variant_key].to_s.upcase)
      return render json: { error: "Unknown variant: #{params[:variant_key]}" }, status: :unprocessable_entity unless variant

      from_key = session.album_variant&.key
      track_position = params[:track_position].to_i
      client_offset = params[:offset].to_f

      resolutions = album.tracks_ordered.filter_map do |track|
        [track, Triptych::Albums::VariantResolver.resolve(track: track, variant: variant)]
      end
      current_pair = resolutions.find { |track, _| track.position == track_position } ||
                     resolutions.find { |_, resolution| resolution.take }
      return render json: { error: "Variant #{variant.key} resolves to nothing playable" }, status: :conflict if current_pair.nil?

      current_track, current_resolution = current_pair
      session.update!(
        album_variant: variant,
        current_take: current_resolution.take,
        album_track_position: current_track.position
      )

      resolutions.each do |_, resolution|
        Triptych::TakeRenderJob.perform_later(resolution.take.id) if resolution.take
      end
      append_switch_log(session, from_key, variant, current_track, client_offset)

      composer = Triptych::Playlist::AlbumComposer.new(session: session)
      track_map = composer.track_map
      resume = clamp_resume(track_map, track_position, client_offset)

      render json: {
        session_id: session.id,
        variant_key: variant.key,
        variant_name: variant.name,
        stream_url: album_stream_url(album, session),
        track_map: track_map,
        resume: resume,
        pending: !current_resolution.take.nil? && current_resolution.take.segment_status != "ready",
        current_status: current_resolution.status,
        complete: composer.complete?
      }
    end

    private

    # Phase 1 JSON API create (unchanged shape) — kept for curl / programmatic
    # use; the AlbumMaker form posts the params[:album] branch instead.
    def create_from_json
      album = nil
      Triptych::Album.transaction do
        album = Triptych::Album.create!(title: params.require(:title), state: "live")
        Array(params[:tracks]).each do |track|
          album.tracks.create!(work_id: track.require(:work_id), position: track.require(:position))
        end
        Array(params[:variants]).each do |variant|
          album.variants.create!(key: variant.require(:key),
                                 name: variant.require(:name),
                                 style_cohort_id: variant.require(:style_cohort_id))
        end
      end
      render json: { id: album.id, slug: album.slug, title: album.title }, status: :created
    rescue ActionController::ParameterMissing, ActiveRecord::RecordInvalid => e
      render json: { error: e.message }, status: :unprocessable_entity
    end

    def apply_form(album)
      Triptych::Albums::FormApply.call(
        album: album,
        title: params.dig(:album, :title),
        positions: params[:positions].presence&.to_unsafe_h || {},
        overrides: params[:overrides].presence&.to_unsafe_h || {},
        variants: params[:variants].presence&.to_unsafe_h || {}
      )
    end

    def render_maker(album:, report:, error:)
      render html: Triptych::Views::AlbumMaker.new(
        album: album, works: picker_works, cohorts: picker_cohorts,
        report: report, token: form_authenticity_token, error: error
      ).render_in(view_context), layout: false
    end

    # Works with at least one ready cover — the honest picker stock — with
    # per-work override takes (all ready covers, deterministic lowest id
    # first, matching VariantResolver's pick).
    def picker_works
      covers = Triptych::Take.segmented.where(kind: "cover")
      Triptych::Work.where(id: covers.select(:work_id)).order(:title).map do |work|
        takes = covers.where(work_id: work.id).order(:id)
        {
          id: work.id, title: work.title, slug: work.slug,
          ready_covers: takes.count,
          cohorts: takes.where.not(style_cohort_id: nil).distinct.count(:style_cohort_id),
          takes: takes.map { |t| { id: t.id, cohort: t.style_cohort&.name, cohort_slug: t.style_cohort&.slug } }
        }
      end
    end

    def picker_cohorts
      Triptych::StyleCohort.order(:slug).map { |c| { id: c.id, slug: c.slug, name: c.name } }
    end

    # Spec §5.5 step 3: seek target is track_map[track].start + offset, but if
    # the offset falls within 1s of the new take's end (durations differ per
    # cohort cover), advance to the next playable track's start instead.
    def clamp_resume(track_map, track_position, offset)
      entry = track_map.find { |t| t[:position] == track_position }
      return { track_position: track_map.first[:position], offset: 0.0 } unless entry

      if offset < entry[:duration] - 1.0
        { track_position: track_position, offset: offset.round(3) }
      else
        nxt = track_map.find { |t| t[:position] > track_position && t[:duration].positive? }
        nxt ? { track_position: nxt[:position], offset: 0.0 }
            : { track_position: track_position, offset: [offset, entry[:duration]].min.round(3) }
      end
    end

    # splice_log-style history on the session's album_switch_log column.
    def append_switch_log(session, from_key, variant, current_track, offset)
      log = session.album_switch_log || []
      log << {
        from: from_key,
        to: variant.key,
        track_position: current_track.position,
        offset: offset.round(3),
        at: Time.current.iso8601
      }
      session.update_column(:album_switch_log, log)
    end

    def current_listener
      Triptych::Listener.default
    end

    # Reuse the listener's live session for this album (keeping its variant);
    # otherwise create one on the album's first variant. current_take = first
    # playable track's resolved take so StreamsController init/segment keep
    # working with zero changes. Returns nil when nothing is playable.
    def ensure_album_session(album)
      session = Triptych::Session.where(listener: current_listener, album_id: album.id)
                                 .where(state: "live").order(:id).last
      return session if session&.current_take_id && session.album_variant_id

      variant = session&.album_variant || album.variants_ordered.first
      return nil unless variant

      resolutions = album.tracks_ordered.filter_map do |track|
        [track, Triptych::Albums::VariantResolver.resolve(track: track, variant: variant)]
      end
      first = resolutions.find { |_, resolution| resolution.take }
      return nil unless first

      if session
        session.update!(album_variant: variant, current_take: first[1].take,
                        stream_mode: "masters", album_track_position: first[0].position)
      else
        session = Triptych::Session.create!(
          listener: current_listener, album: album, album_variant: variant,
          current_take: first[1].take, stream_mode: "masters", state: "live",
          album_track_position: first[0].position
        )
      end

      resolutions.each do |_, resolution|
        Triptych::TakeRenderJob.perform_later(resolution.take.id) if resolution.take
      end
      session
    end

    def album_stream_url(album, session)
      "/trip/albums/#{album.id}/playlist.m3u8?session_id=#{session.id}"
    end
  end
end
