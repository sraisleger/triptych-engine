module Triptych
  # /trip/playlists — the parallel playlist arranger. Pool of multiplex
  # catalog tracks (AudioProfiler rows) on the left, 1..N playlist lanes
  # side-by-side on the right. HTML page is self-contained; arrangement
  # mutations are small JSON endpoints hit by the Stimulus controller.
  class PlaylistsController < ApplicationController
    ENERGY_BANDS = { "low" => 0.0..0.33, "mid" => 0.33..0.66, "high" => 0.66..1.01 }.freeze

    # GET /trip/playlists
    def index
      AudioProfiler::FeedAutoscan.maybe_enqueue
      render html: Triptych::Views::PlaylistArranger.new(
        lanes: lanes_with_items,
        pool: filtered_pool,
        facets: pool_facets,
        filters: filter_params,
        token: form_authenticity_token,
        notice: flash[:notice],
        vocabulary: pool_vocabulary,
        assignments: lane_assignments,
        feed_status: feed_status,
        highlight_profile_id: params[:highlight_profile_id].presence&.to_i
      ).render_in(view_context), layout: false
    end

    # POST /trip/playlists/lanes — {name}
    def create_lane
      lane = Triptych::Playlists::Lane.create!(name: params[:name].presence || "Untitled lane")
      render json: lane_json(lane), status: :created
    end

    # PATCH /trip/playlists/lanes/:id — {name}
    def update_lane
      lane = find_lane
      lane.update!(name: params[:name].presence || lane.name)
      render json: lane_json(lane)
    end

    # DELETE /trip/playlists/lanes/:id — soft-deletes lane + items
    def destroy_lane
      lane = find_lane
      lane.items.each(&:soft_delete!)
      lane.soft_delete!
      head :no_content
    end

    # POST /trip/playlists/items — {lane_id, audio_profile_id, position?}
    def create_item
      lane = Triptych::Playlists::Lane.active.find(params[:lane_id])
      profile = AudioProfiler::AudioProfile.find(params[:audio_profile_id])

      # Playlist exclusivity (default mode): a track belongs to at most one
      # lane at a time. Adding it here soft-deletes it everywhere else —
      # effectively a move. Clients pass exclusive=false to allow duplicates.
      removed_from = []
      if exclusive?
        removed_from = enforce_exclusivity(profile.id, except_lane: lane)
      end

      item = lane.add_item!(
        file_path: profile.file_path,
        audio_profile_id: profile.id,
        snapshot: snapshot_for(profile)
      )
      if params[:position].present?
        insert_at(lane, item, params[:position].to_i)
      end
      render json: item_json(item).merge("removed_from" => removed_from), status: :created
    end

    # PATCH /trip/playlists/items/:id/move — {lane_id, position}
    # Handles both in-lane reorder and cross-lane moves. Positions are
    # 1-based, computed against the target lane's items excluding this one.
    def move_item
      item = Triptych::Playlists::Item.active.find(params[:id])
      target = Triptych::Playlists::Lane.active.find(params[:lane_id])
      insert_at(target, item, params[:position].to_i)
      render json: item_json(item)
    end

    # DELETE /trip/playlists/items/:id
    def destroy_item
      item = Triptych::Playlists::Item.active.find(params[:id])
      lane = item.lane
      item.soft_delete!
      lane&.resequence!
      head :no_content
    end

    # GET /trip/playlists/waveforms/:audio_profile_id — cached ffmpeg
    # showwavespic render used by the bottom preview transport.
    def waveform
      profile = AudioProfiler::AudioProfile.find_by(id: params[:audio_profile_id])
      return head :not_found unless profile

      path = Triptych::Playlists::Waveform.for_profile(profile)
      return head :not_found unless path && File.exist?(path)

      response.headers["Cache-Control"] = "public, max-age=3600"
      send_file path, type: "image/png", disposition: "inline"
    end

    private

    def feed_status
      report = AudioProfiler::FeedScanner.last_report
      finished_at = begin
        Time.iso8601(report["finished_at"].to_s) if report&.dig("finished_at").present?
      rescue ArgumentError
        nil
      end
      {
        autoscan_enabled: AudioProfiler::FeedAutoscan.enabled?,
        last_scan_finished_at: finished_at
      }
    end

    def exclusive?
      params[:exclusive].to_s != "false"
    end

    # Soft-delete every item referencing this profile in lanes other than
    # the target; returns affected lane ids so clients can update the DOM.
    def enforce_exclusivity(audio_profile_id, except_lane:)
      affected = []
      scope = Triptych::Playlists::Item.active.where.not(parent_id: except_lane.id)
      scope.find_each do |item|
        next unless item.audio_profile_id.to_i == audio_profile_id.to_i
        lane = item.lane
        affected << item.parent_id
        item.soft_delete!
        lane&.resequence!
      end
      affected.uniq
    end

    def pool_vocabulary
      Triptych::TagColors.vocabulary_for(
        AudioProfiler::AudioProfile.where.not(semantic_data: nil).to_a
      )
    end

    # audio_profile_id → [lane_id, ...] across all active lanes — lets pool
    # cards show where a track already lives (and explains disappearances
    # under exclusivity).
    def lane_assignments
      map = Hash.new { |h, k| h[k] = [] }
      Triptych::Playlists::Item.active.find_each do |item|
        map[item.audio_profile_id.to_i] << item.parent_id if item.audio_profile_id
      end
      map
    end

    def find_lane
      Triptych::Playlists::Lane.active.find(params[:id])
    end

    # Move item into lane at 1-based position (clamped), resequencing both
    # source and target lanes so seq stays a clean 1..n ordering.
    def insert_at(lane, item, position)
      source_lane = item.lane # capture BEFORE reparenting — item.lane reads live parent_id
      others = lane.items.reject { |i| i.id == item.id }
      position = 1 if position < 1
      position = others.size + 1 if position > others.size + 1
      others.insert(position - 1, item)
      others.each_with_index do |i, idx|
        changes = { seq: idx + 1 }
        changes[:parent_id] = lane.id if i.id == item.id
        i.update!(changes)
      end
      source_lane&.resequence! if source_lane && source_lane.id != lane.id
      item.reload
    end

    def snapshot_for(profile)
      ac = profile.acoustic_data.to_h
      sem = profile.semantic_data.to_h
      {
        "title" => profile.title,
        "duration_sec" => ac["duration_sec"],
        "bpm" => ac["bpm"],
        "time_signature" => ac["time_signature"],
        "key" => ac["key"],
        "energy" => ac["energy"],
        "genres" => Array(sem["primary_genres"]).first(3),
        "moods" => Array(sem["moods"]).first(4),
        "vocal_gender" => sem.dig("vocal_profile", "gender"),
        "vocal_register" => sem.dig("vocal_profile", "register"),
        "vocal_character" => sem.dig("vocal_profile", "character")
      }
    end

    def lanes_with_items
      Triptych::Playlists::Lane.arranged.map do |lane|
        { lane: lane, items: lane.items.to_a }
      end
    end

    def lane_json(lane)
      { id: lane.id, name: lane.name, item_count: lane.items.size,
        total_duration: lane.total_duration.round(1) }
    end

    def item_json(item)
      { id: item.id, lane_id: item.parent_id, seq: item.seq,
        file_path: item.file_path, stream_url: item.stream_url,
        snapshot: item.snapshot }
    end

    # ----- pool -----

    def filter_params
      {
        q: params[:q].to_s.strip.presence,
        key: params[:key].presence,
        genre: params[:genre].presence,
        mood: params[:mood].presence,
        energy: params[:energy].presence,
        bpm_min: params[:bpm_min].presence,
        bpm_max: params[:bpm_max].presence,
        sort: params[:sort].presence || "title"
      }
    end

    def filtered_pool
      scope = AudioProfiler::AudioProfile.where.not(acoustic_data: nil)
      rows = scope.to_a
      f = filter_params

      if f[:q]
        q = f[:q].downcase
        rows = rows.select do |p|
          p.title.to_s.downcase.include?(q) || p.file_path.to_s.downcase.include?(q)
        end
      end
      rows = rows.select { |p| p.acoustic_data["key"] == f[:key] } if f[:key]
      if f[:genre]
        rows = rows.select { |p| genres_of(p).any? { |g| g.include?(f[:genre].downcase) } }
      end
      if f[:mood]
        rows = rows.select { |p| moods_of(p).any? { |m| m.include?(f[:mood].downcase) } }
      end
      if f[:energy] && ENERGY_BANDS[f[:energy]]
        band = ENERGY_BANDS[f[:energy]]
        rows = rows.select { |p| band.cover?(p.acoustic_data["energy"].to_f) }
      end
      if f[:bpm_min]
        rows = rows.select { |p| p.acoustic_data["bpm"].to_f >= f[:bpm_min].to_f }
      end
      if f[:bpm_max]
        rows = rows.select { |p| p.acoustic_data["bpm"].to_f <= f[:bpm_max].to_f }
      end

      sort_rows(rows, f[:sort])
    end

    def sort_rows(rows, sort)
      case sort
      when "bpm" then rows.sort_by { |p| p.acoustic_data["bpm"].to_f }
      when "energy" then rows.sort_by { |p| -p.acoustic_data["energy"].to_f }
      when "key" then rows.sort_by { |p| p.acoustic_data["key"].to_s }
      when "duration" then rows.sort_by { |p| p.acoustic_data["duration_sec"].to_f }
      else rows.sort_by { |p| [song_group(p), p.title.to_s] }
      end
    end

    # Group variants under their song folder so the pool reads album-style:
    # "Suckerpunch" takes 1..n together rather than scattered alphabetically.
    def song_group(profile)
      profile.file_path.to_s[%r{catalog/[^/]+}, 0].to_s.sub("catalog/", "").sub(/\A\d+-/, "").downcase
    end

    def genres_of(profile)
      Array(profile.semantic_data.to_h["primary_genres"]).map { |g| g.to_s.downcase }
    end

    def moods_of(profile)
      Array(profile.semantic_data.to_h["moods"]).map { |m| m.to_s.downcase }
    end

    def pool_facets
      rows = AudioProfiler::AudioProfile.where.not(acoustic_data: nil).to_a
      {
        keys: rows.map { |p| p.acoustic_data["key"] }.compact.uniq.sort,
        genres: rows.flat_map { |p| Array(p.semantic_data.to_h["primary_genres"]) }.compact.uniq.sort.first(40),
        moods: rows.flat_map { |p| Array(p.semantic_data.to_h["moods"]) }.compact.uniq.sort.first(40)
      }
    end
  end
end
