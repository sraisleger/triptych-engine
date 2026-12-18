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
        items_by_lane: items_by_lane,
        generator_model: Triptych::LLM::DEFAULT_MODEL,
        render_sources: render_sources,
        token: form_authenticity_token,
        notice: flash[:notice]
      ).render_in(view_context), layout: false
    end

    # POST /trip/radio/breaks
    def create
      brk = Triptych::Radio::Break.new(break_params)
      brk.status = "draft" # everything starts as a draft — rule 6
      attach_audio(brk) if params[:audio].present? || params[:audio_source_id].present?

      if brk.save
        redirect_to "/trip/radio/breaks", notice: "break drafted: #{brk.name}"
      else
        redirect_to "/trip/radio/breaks", notice: "error: #{brk.errors.full_messages.to_sentence}"
      end
    end

    # POST /trip/radio/breaks/generate — LLM-drafted break (B2). Always lands
    # as a draft; nothing airs until the operator approves it here.
    def generate
      lane = Triptych::Playlists::Lane.active.find(params[:lane_id])
      item = params[:item_id].present? ? lane.items.detect { |i| i.id.to_s == params[:item_id].to_s } : nil
      kind = params[:kind].presence || "dj_intro"

      if kind == "talk_short"
        Triptych::Radio::TalkShortJob.perform_later(
          lane_id: lane.id,
          item_id: item&.id,
          premise: params[:premise].presence
        )
        redirect_to "/trip/radio/breaks", notice: "talk-short generation queued — the scene draft will appear here when finished"
      else
        brk = Triptych::Radio::BreakWriter.new(lane: lane, kind: kind, item: item).write!
        redirect_to "/trip/radio/breaks", notice: "draft generated: #{brk.name} — review and approve to air"
      end
    rescue StandardError => e
      redirect_to "/trip/radio/breaks", notice: "generation failed: #{e.message}"
    end

    # POST /trip/radio/breaks/:id/voice — render approved copy through the
    # OpenRouter speech seam (B3). Manual uploads remain possible, but this is
    # the canonical generated-audio path.
    def voice
      brk = Triptych::Radio::Break.active.find(params[:id])
      Triptych::Radio::Voicer.new(brk).voice!
      redirect_to "/trip/radio/breaks", notice: "voiced: #{brk.name}"
    rescue StandardError => e
      redirect_to "/trip/radio/breaks", notice: "voicing failed: #{e.message}"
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
        script_changed = params.key?(:script) && attrs[:content].to_s != brk.content.to_s
        attrs[:data] = brk.data_hash.merge(attrs[:data]) # keep asset_path, provenance
        if script_changed && brk.asset_path.present?
          attrs[:data] = attrs[:data].merge(
            "asset_path" => nil,
            "stale_asset_path" => brk.asset_path,
            "voice_stale" => true
          )
        end
        brk.assign_attributes(attrs)
        attach_audio(brk) if params[:audio].present? || params[:audio_source_id].present?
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

    # Point asset_path at an Audio Editor render — the file is referenced in
    # place (renders are durable, never overwritten). Same outcome as upload.
    def attach_rendered(brk)
      source = Triptych::AudioEditor::Source.active.find_by(id: params[:audio_source_id])
      raise ActiveRecord::RecordNotFound unless source&.file_present?

      data = brk.data_hash.merge("asset_path" => source.file_path, "voice_stale" => false,
                                 "duration_sec" => source.duration_sec, "source" => "audio_editor")
      data.delete("stale_asset_path")
      brk[:data] = data
    end

    def render_sources
      Triptych::AudioEditor::Source.active.where("json_extract(data, '$.origin') = ?", "render").ordered.to_a
    end

    # Store the upload under public/audio/breaks/ and point asset_path at it.
    def attach_audio(brk)
      return attach_rendered(brk) if params[:audio_source_id].present?

      upload = params[:audio]
      dir = Rails.root.join(ASSET_DIR)
      FileUtils.mkdir_p(dir)
      filename = "#{Time.current.strftime('%Y%m%d%H%M%S')}-#{upload.original_filename.gsub(/[^a-zA-Z0-9.\-_]/, '-')}"
      path = dir.join(filename)
      File.binwrite(path, upload.read)
      data = brk.data_hash.merge("asset_path" => ASSET_DIR + "/" + filename, "voice_stale" => false)
      data.delete("stale_asset_path")
      brk[:data] = data
    end

    def items_by_lane
      Triptych::Playlists::Lane.active.ordered.index_with do |lane|
        lane.items.map { |item| [item.id, item.snapshot["title"]] }
      end
    end

    def song_keys
      Triptych::Playlists::Lane.active.ordered.flat_map do |lane|
        lane.items.map { |item| [Triptych::Radio::SongKey.for(item), item.snapshot["title"]] }
      end.uniq(&:first).sort_by(&:first)
    end
  end
end
