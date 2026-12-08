# frozen_string_literal: true

module Triptych
  # /trip/storyboard — first-pass operator editor for dream-map boards.
  class StoryboardController < ApplicationController
    def show
      board = find_board
      scene = board.scene_for(params[:song_key]) if params[:song_key].present?
      render html: Views::Storyboard::Editor.new(board:, scene:, token: form_authenticity_token, notice: flash[:notice]).render_in(view_context), layout: false
    end

    def update_scene
      scene = Triptych::Storyboard::Scene.active.find(params[:scene_id])
      %w[intertitle motif elsewhere transition motion_note lyric_influence].each do |key|
        scene.public_send("#{key}=", params[key]) if params.key?(key)
      end
      scene.save!
      redirect_to "/trip/storyboard/#{scene.board.realm}/#{scene.song_key}", notice: "scene updated"
    end

    def upload_plate
      frame = Triptych::Storyboard::Frame.active.find(params[:frame_id])
      upload = params[:image]
      raise ArgumentError, "image required" unless upload

      scene = frame.scene
      board = scene.board
      rel_dir = "public/storyboard/#{board.realm}/#{scene.song_key}"
      dir = Rails.root.join(rel_dir)
      FileUtils.mkdir_p(dir)
      filename = "#{Time.current.strftime('%Y%m%d%H%M%S')}-#{upload.original_filename.gsub(/[^a-zA-Z0-9.\-_]/, '-')}"
      File.binwrite(dir.join(filename), upload.read)
      plate = Triptych::Storyboard::Plate.create!(parent_id: frame.id, name: upload.original_filename, frmt: "uploaded", status: "ready", data: { "file_path" => "#{rel_dir}/#{filename}", "aspect" => board.aspect, "lyric_influence" => scene.effective_lyric_influence })
      frame.activate_plate!(plate)
      redirect_to "/trip/storyboard/#{board.realm}/#{scene.song_key}", notice: "plate uploaded; frame returned to draft"
    end

    def activate_plate
      plate = Triptych::Storyboard::Plate.active.find(params[:plate_id])
      plate.activate!
      frame = plate.frame
      redirect_to "/trip/storyboard/#{frame.scene.board.realm}/#{frame.scene.song_key}", notice: "plate activated; frame returned to draft"
    end

    def update_frame
      frame = Triptych::Storyboard::Frame.active.find(params[:frame_id])
      case params[:commit]
      when "approve" then frame.approve!
      when "retire" then frame.update!(status: "retired")
      when "redraft" then frame.update!(status: "draft")
      else
        frame.in_ms = params[:in_ms].to_i if params.key?(:in_ms)
        frame.out_ms = params[:out_ms].to_i if params.key?(:out_ms)
        frame.caption = params[:caption] if params.key?(:caption)
        frame.save!
      end
      redirect_to "/trip/storyboard/#{frame.scene.board.realm}/#{frame.scene.song_key}", notice: "frame updated"
    end

    def draft_structure
      scene = Triptych::Storyboard::Scene.active.find(params[:scene_id])
      item = scene.board&.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == scene.song_key }
      result = Triptych::Storyboard::Skeleton.call(scene:, item:, replace: true)
      redirect_to "/trip/storyboard/#{scene.board.realm}/#{scene.song_key}", notice: "structure drafted: #{result[:created]} frames (#{result[:quality]})"
    rescue => e
      redirect_to "/trip/storyboard/#{scene.board.realm}/#{scene.song_key}", notice: "structure draft failed: #{e.message}"
    end

    private

    def find_board
      realm = params[:realm].presence || "meantime"
      Triptych::Storyboard::Board.for_realm(realm).first || Triptych::Storyboard::Seed.call && Triptych::Storyboard::Board.for_realm(realm).first!
    end
  end
end
