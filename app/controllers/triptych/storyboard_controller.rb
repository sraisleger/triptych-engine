# frozen_string_literal: true

module Triptych
  # /trip/storyboard — operator editor for dream-map boards (S1).
  class StoryboardController < ApplicationController
    def show
      board = find_board
      scene = board.scene_for(params[:song_key]) if params[:song_key].present?
      resume_stalled_plates(scene) if scene
      item = scene && board.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == scene.song_key }
      timing = scene && Triptych::Storyboard::TimingSource.for_item(item)
      waveform_url = item&.live_profile ? "/trip/playlists/waveforms/#{item.live_profile.id}" : nil
      batch = scene.nil? ? Triptych::Storyboard::BatchPlan.new(board).reconcile! : nil
      projection = Triptych::Storyboard::Projection.call(board:) if scene.nil?
      export_state = scene && begin
        sf = Triptych::Storyboard::AnimaticExportJob.status_file(scene)
        File.exist?(sf) ? JSON.parse(File.read(sf)) : nil
      end
      timing_changed = scene && scene.timing_changed?(timing)
      triptych = nil
      if scene && params[:view] == "triptych"
        triptych = Triptych::Storyboard::Board::REALMS.map do |realm|
          board_r = Triptych::Storyboard::Board.for_realm(realm).first
          scene_r = board_r&.scene_for(scene.song_key)
          next nil unless scene_r
          item_r = board_r.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == scene_r.song_key }
          { board: board_r, scene: scene_r, item: item_r, timing: Triptych::Storyboard::TimingSource.for_item(item_r) }
        end.compact
      end
      render html: Views::Storyboard::Editor.new(
        board:, scene:, item:, timing:, waveform_url:, batch:, timing_changed:, triptych:,
          shuffle: params[:shuffle].presence, projection:, export_state:,
        token: form_authenticity_token, notice: flash[:notice]
      ).render_in(view_context), layout: false
    end

    def update_scene
      scene = Triptych::Storyboard::Scene.active.find(params[:scene_id])
      %w[intertitle motif elsewhere transition motion_note lyric_influence intertitle_in_ms intertitle_out_ms].each do |key|
        scene.public_send("#{key}=", params[key]) if params.key?(key)
      end
      scene.save!
      redirect_to scene_path_for(scene), notice: "scene updated"
    end

    def upload_plate
      frame = Triptych::Storyboard::Frame.active.find(params[:frame_id])
      upload = params[:image]
      raise ArgumentError, "image required" unless upload

      scene = frame.scene
      board = scene.board
      rel_dir = Triptych::Storyboard.storage_dir(board.realm, scene.song_key)
      image = Triptych::Storyboard::PlateImage.process(
        upload, original_filename: upload.original_filename, dest_dir_relative: rel_dir
      )
      plate = Triptych::Storyboard::Plate.create!(
        parent_id: frame.id, name: upload.original_filename, frmt: "uploaded", status: "ready",
        data: {
          "file_path" => image.file_path, "thumb_path" => image.thumb_path,
          "width" => image.width, "height" => image.height,
          "aspect" => board.aspect, "lyric_influence" => scene.effective_lyric_influence
        }
      )
      frame.activate_plate!(plate)
      redirect_to scene_path_for(scene), notice: "plate uploaded; frame returned to draft"
    rescue ArgumentError => e
      redirect_to scene_path_for(frame.scene), notice: "upload failed: #{e.message}"
    end

    def activate_plate
      plate = Triptych::Storyboard::Plate.active.find(params[:plate_id])
      plate.activate!
      frame = plate.frame
      redirect_to scene_path_for(frame.scene), notice: "plate activated; frame returned to draft"
    end

    def update_frame
      frame = Triptych::Storyboard::Frame.active.find(params[:frame_id])
      case params[:commit]
      when "approve"
        frame.approve!
        item = frame.scene&.board&.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == frame.scene.song_key }
        frame.scene&.capture_timing_snapshot!(Triptych::Storyboard::TimingSource.for_item(item))
      when "retire" then frame.update!(status: "retired")
      when "redraft" then frame.update!(status: "draft")
      when "snap_in_line", "snap_in_section", "snap_out_line", "snap_out_section"
        apply_snap(frame, params[:commit])
      else
        frame.in_ms = parse_timecode_ms(params[:in_ms]) if params.key?(:in_ms)
        frame.out_ms = parse_timecode_ms(params[:out_ms]) if params.key?(:out_ms)
        if params[:snap_json].present?
          begin
            frame.snap = JSON.parse(params[:snap_json])
          rescue JSON::ParserError
            nil
          end
        end
        frame.caption = params[:caption] if params.key?(:caption)
        frame.save!
      end
      redirect_to scene_path_for(frame.scene), notice: "frame updated"
    rescue ActiveRecord::RecordInvalid => e
      redirect_to scene_path_for(frame.scene), notice: "frame error: #{e.record.errors.full_messages.to_sentence}"
    end

def generate_plate
  frame = Triptych::Storyboard::Frame.active.find(params[:frame_id])
  Triptych::Storyboard::GeneratePlateJob.perform_later(
    frame.id,
    model_slug: params[:model_slug].presence,
    prompt_override: params[:prompt_override].presence,
    derived_from_plate_id: params[:derived_from_plate_id].presence
  )
  redirect_to scene_path_for(frame.scene), notice: "plate generation queued"
rescue => e
  redirect_to scene_path_for(frame.scene), notice: "generation failed: #{e.message}"
end

def generate_canary
  board = Triptych::Storyboard::Board.active.find(params[:board_id])
  Triptych::Storyboard::BatchPlan.new(board).launch_canary!
  redirect_to "/trip/storyboard/#{board.realm}", notice: "canary generation queued — review and approve it to unlock batching"
rescue => e
  redirect_to "/trip/storyboard/#{board.realm}", notice: "canary failed: #{e.message}"
end

def generate_batch
  board = Triptych::Storyboard::Board.active.find(params[:board_id])
  count = Triptych::Storyboard::BatchPlan.new(board).launch_batch!
  redirect_to "/trip/storyboard/#{board.realm}", notice: "batch queued: #{count} plates"
rescue => e
  redirect_to "/trip/storyboard/#{board.realm}", notice: "batch failed: #{e.message}"
end

    def split_frame
      frame = Triptych::Storyboard::Frame.active.find(params[:frame_id])
      Triptych::Storyboard::FrameSplitter.call(frame:, at_ms: params[:at_ms])
      redirect_to scene_path_for(frame.scene), notice: "frame split at #{params[:at_ms]}ms"
    rescue ArgumentError => e
      redirect_to scene_path_for(frame.scene), notice: "split failed: #{e.message}"
    end

    def draft_structure
      scene = Triptych::Storyboard::Scene.active.find(params[:scene_id])
      item = scene.board&.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == scene.song_key }
      result = Triptych::Storyboard::Skeleton.call(scene:, item:, replace: true)
      scene.capture_timing_snapshot!(Triptych::Storyboard::TimingSource.for_item(item))
      redirect_to scene_path_for(scene), notice: "structure drafted: #{result[:created]} frames (#{result[:quality]})"
    rescue => e
      redirect_to scene_path_for(scene), notice: "structure draft failed: #{e.message}"
    end

    # Snap frame edges to the nearest structural boundary of the requested
    # kind. Ordinal-addressed snap metadata is recorded on the frame so the
    # placement can be re-resolved against other renditions.
    def apply_snap(frame, commit)
      scene = frame.scene
      item = scene&.board&.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == scene.song_key }
      timing = Triptych::Storyboard::TimingSource.for_item(item)
      kind = commit.end_with?("line") ? "line" : "section"
      edge = commit.include?("in") ? "in" : "out"
      ms_field = edge == "in" ? :in_ms : :out_ms
      current = frame.public_send(ms_field).to_i
      candidates = timing.snap_targets.select { |t| t["kind"] == kind && t["edge"] == "start" }
      nearest = candidates.min_by { |t| (t["ms"] - current).abs }
      raise ArgumentError, "no #{kind} boundaries available for this timing" unless nearest

      frame.public_send("#{ms_field}=", nearest["ms"])
      snap = frame.snap.to_h
      snap[edge] = { "kind" => kind, "ordinal" => nearest["ordinal"], "edge" => "start" }
      frame.snap = snap
      frame.save!
    end

    # SB-600: read-only player contract. Approved frames only, song-relative
    # timings, image URLs, intertitle cues, transitions — plus the fallback
    # material the player needs when a scene is thin (§8 fallback chain).
    def frames
      board = Triptych::Storyboard::Board.for_realm(params[:realm]).first
      return render json: { error: "unknown realm" }, status: :not_found unless board

      scene = board.scene_for(params[:song_key])
      frames = scene ? scene.frames.approved.sort_by { |f| f.in_ms.to_i }.filter_map { |f| frame_contract(f, scene) } : []

      render json: {
        song_key: params[:song_key],
        realm: board.realm,
        frames:,
        fallback: {
          key_art_url: board.key_art_url,
          intertitle: scene&.intertitle,
          scene_present: scene.present?
        }
      }
    end

    private

    # Async jobs die with the server process, so a plate left "pending"
    # across a restart never finishes polling and the editor auto-reloads
    # forever. Kick a fresh poll for plates that have a prediction but
    # haven't been touched recently; plates with no prediction are failed
    # by PlateJob itself. Throttled by updated_at so the 5s auto-reload
    # doesn't multiply jobs.
    def resume_stalled_plates(scene)
      scene.frames.includes(:plates).flat_map(&:plates).select { |pl| pl.status == "pending" }.each do |plate|
        next unless plate.prediction_id.present?
        next if plate.updated_at > 30.seconds.ago

        Triptych::Storyboard::PlateJob.perform_later(plate.id, poll_count: 0)
        plate.touch
      end
    rescue StandardError => e
      Rails.logger.warn("[Storyboard] resume_stalled_plates: #{e.message}")
    end

    private

    def frame_contract(frame, scene)
      plate = frame.active_plate
      return nil unless plate&.ready? && plate.file_path.present?

      {
        start_ms: frame.in_ms.to_i,
        end_ms: frame.out_ms.to_i.zero? ? nil : frame.out_ms.to_i,
        image_url: plate.stream_url,
        intertitle: {
          text: frame.caption.presence || scene.intertitle.presence,
          in_ms: frame.intertitle_in_ms,
          out_ms: frame.intertitle_out_ms
        },
        transition_in: frame.transition.presence || "cut"
      }
    end


    def scene_path_for(scene)
      "/trip/storyboard/#{scene.board.realm}/#{scene.song_key}"
    end

    # Accepts "1:02.003", "1:02", "62.5s", or integer milliseconds "62003".
    def parse_timecode_ms(raw)
      str = raw.to_s.strip
      return nil if str.blank?
      if str =~ /\A(\d+):(\d{1,2})(?:\.(\d{1,3}))?\z/
        mins = Regexp.last_match(1).to_i
        secs = Regexp.last_match(2).to_i
        ms = Regexp.last_match(3).to_s.ljust(3, "0").to_i
        ((mins * 60) + secs) * 1000 + ms
      elsif str =~ /\A(\d+(?:\.\d+)?)s\z/i
        (Regexp.last_match(1).to_f * 1000).round
      else
        str.to_i
      end
    end

    def find_board
      realm = params[:realm].presence || "meantime"
      Triptych::Storyboard::Board.for_realm(realm).first || begin
        Triptych::Storyboard::Seed.call
        Triptych::Storyboard::Board.for_realm(realm).first!
      end
    end
  end
end
