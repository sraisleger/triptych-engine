# frozen_string_literal: true

module Triptych
  # /trip/radio/breaks — the break library: hand-made radio breaks (spec
  # v0.3 phase B1). Script text + optional audio upload; only approved
  # breaks air (boundary rule 6).
  class RadioBreaksController < ApplicationController
    ASSET_DIR = "public/audio/breaks"

    # GET /trip/radio/breaks
    def index
      render html: Triptych::Views::RadioBreaks.new(
        breaks: Triptych::Radio::Break.active.ordered.to_a,
        lanes: Triptych::Playlists::Lane.active.ordered.to_a,
        song_keys: song_keys,
        token: form_authenticity_token,
        notice: flash[:notice]
      ).render_in(view_context), layout: false
    end

    # POST /trip/radio/breaks
    def create
      brk = Triptych::Radio::Break.new(break_params)
      brk.status = "draft" # everything starts as a draft — rule 6
      attach_audio(brk) if params[:audio].present?

      if brk.save
        redirect_to "/trip/radio/breaks", notice: "break drafted: #{brk.name}"
      else
        redirect_to "/trip/radio/breaks", notice: "error: #{brk.errors.full_messages.to_sentence}"
      end
    end

    # PATCH /trip/radio/breaks/:id — inline edits + status transitions
    def update
      brk = Triptych::Radio::Break.active.find(params[:id])

      case params[:commit]
      when "approve" then brk.status = "approved"
      when "retire"  then brk.status = "retired"
      when "redraft" then brk.status = "draft"
      else
        attrs = break_params
        attrs[:data] = brk.data_hash.merge(attrs[:data]) # keep asset_path, provenance
        brk.assign_attributes(attrs)
        attach_audio(brk) if params[:audio].present?
      end

      brk.save!
      redirect_to "/trip/radio/breaks", notice: "updated: #{brk.name}"
    end

    # DELETE /trip/radio/breaks/:id — soft delete
    def destroy
      Triptych::Radio::Break.active.find(params[:id]).soft_delete!
      redirect_to "/trip/radio/breaks", notice: "deleted"
    end

    private

    def break_params
      {
        name: params[:name].presence || "untitled break",
        frmt: params[:kind].presence || "callsign",
        parent_id: params[:lane_id].presence,
        content: params[:script],
        data: {
          "song_key" => params[:song_key].presence,
          "placement" => params[:placement].presence || "floating",
          "duration_sec" => params[:duration_sec].presence&.to_f,
          "source" => "hand"
        }.compact
      }
    end

    # Store the upload under public/audio/breaks/ and point asset_path at it.
    def attach_audio(brk)
      upload = params[:audio]
      dir = Rails.root.join(ASSET_DIR)
      FileUtils.mkdir_p(dir)
      filename = "#{Time.current.strftime('%Y%m%d%H%M%S')}-#{upload.original_filename.gsub(/[^a-zA-Z0-9.\-_]/, '-')}"
      path = dir.join(filename)
      File.binwrite(path, upload.read)
      data = brk.data_hash.merge("asset_path" => ASSET_DIR + "/" + filename)
      brk[:data] = data
    end

    def song_keys
      Triptych::Playlists::Lane.active.ordered.flat_map do |lane|
        lane.items.map { |item| [Triptych::Radio::SongKey.for(item), item.snapshot["title"]] }
      end.uniq(&:first).sort_by(&:first)
    end
  end
end
