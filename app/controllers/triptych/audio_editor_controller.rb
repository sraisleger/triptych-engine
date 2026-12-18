# frozen_string_literal: true

module Triptych
  # /trip/audio_editor — non-destructive audio cut/stitch/split. Every write
  # either edits metadata (markers, clips, sequences) or creates a NEW audio
  # file; no endpoint modifies or deletes audio on disk.
  class AudioEditorController < ApplicationController
    AE = Triptych::AudioEditor

    rescue_from ActiveRecord::RecordNotFound do
      render json: { error: "not found" }, status: :not_found
    end
    rescue_from ActiveRecord::RecordInvalid do |e|
      render json: { error: e.record.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
    rescue_from ArgumentError do |e|
      render json: { error: e.message }, status: :unprocessable_entity
    end
    rescue_from AE::DiskGuard::InsufficientSpace do |e|
      render json: { error: e.message }, status: 507
    end

    # GET /trip/audio_editor
    def index
      render html: Triptych::Views::AudioEditor.new(state: state_json, token: form_authenticity_token)
                     .render_in(view_context), layout: false
    end

    # GET /trip/audio_editor/state
    def state
      render json: state_json
    end

    # GET /trip/audio_editor/library?q= — profiled library tracks that can be
    # referenced (not copied) as sources.
    def library
      scope = AudioProfiler::AudioProfile.where(status: "complete")
      if params[:q].present?
        like = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s)}%"
        scope = scope.where("title LIKE ? OR file_path LIKE ?", like, like)
      end
      rows = scope.order(updated_at: :desc).limit(40).map do |p|
        { id: p.id, title: p.title.presence || File.basename(p.file_path.to_s), file: File.basename(p.file_path.to_s) }
      end
      render json: rows
    end

    # POST /trip/audio_editor/sources — multipart `audio` upload, or
    # {audio_profile_id} to reference a library track in place.
    def create_source
      source = params[:audio].present? ? upload_source(params[:audio]) : library_source(params[:audio_profile_id])
      render json: source.as_json_summary, status: :created
    end

    # PATCH /trip/audio_editor/sources/:id — {name?, markers?}
    def update_source
      source = find_source
      source.name = params[:name].to_s[0, 120] if params[:name].present?
      source.markers = marker_params if params.key?(:markers)
      source.save!
      render json: source.as_json_summary
    end

    # DELETE /trip/audio_editor/sources/:id — soft delete; the file stays.
    def destroy_source
      find_source.soft_delete!
      head :no_content
    end

    # GET /trip/audio_editor/sources/:id/audio
    def audio
      source = find_source
      return head(:not_found) unless source.file_present?

      send_file source.absolute_path, type: Rack::Mime.mime_type(source.absolute_path.extname, "audio/mpeg"),
                                     filename: "#{source.name}#{source.absolute_path.extname}",
                                     disposition: params[:download] ? "attachment" : "inline"
    end

    # POST /trip/audio_editor/sources/:id/split — one clip per span between
    # markers (plus head/tail). Non-destructive; pass render:true to also queue
    # a render of every new clip into its own file.
    def split_source
      source = find_source
      dur = source.duration_sec.to_f
      points = ([0.0] + source.markers.map { |m| m["t"].to_f } + [dur]).uniq.sort
      spans = points.each_cons(2).select { |a, b| b - a >= 0.05 }
      raise ArgumentError, "drop at least one marker first" if spans.size < 2

      clips = AE::Clip.transaction do
        spans.each_with_index.map do |(a, b), i|
          AE::Clip.create!(parent_id: source.id, name: "#{source.name} · part #{i + 1}", data: { "in_sec" => a, "out_sec" => b })
        end
      end
      render_record = queue_render(AE::Plan.from_clips(clips), "#{source.name} split") if params[:render].to_s == "true"
      render json: { clips: clips.map(&:as_json_summary), render: render_record&.as_json_summary }, status: :created
    end

    # GET /trip/audio_editor/assets — catalog of rendered tracks for other
    # surfaces (radio breaks, playlists, storyboard soundtracks). The file is
    # the contract: every entry carries its own playback/download URL.
    def assets
      rows = AE::Source.active.where("json_extract(data, '$.origin') = ?", "render").ordered.map do |src|
        {
          id: src.id, name: src.name, duration_sec: src.duration_sec, format: src.frmt,
          url: "/trip/audio_editor/sources/#{src.id}/audio",
          download_url: "/trip/audio_editor/sources/#{src.id}/audio?download=1"
        }
      end
      render json: rows
    end

    # POST /trip/audio_editor/sources/:id/send_to — push a source into another
    # surface. to=radio_break (optional break_id attaches to an existing break,
    # otherwise drafts a new one) | to=playlist (lane_id required). The render
    # file itself is referenced — no copy, no overwrite.
    def send_to
      source = find_source
      case params[:to]
      when "radio_break"
        brk = attach_to_break(source)
        render json: { ok: true, message: "attached to break '#{brk.name}'", break_id: brk.id }
      when "playlist"
        lane = Triptych::Playlists::Lane.active.find(params[:lane_id])
        item = lane.add_item!(
          file_path: source.file_path,
          snapshot: { "title" => source.name, "duration_sec" => source.duration_sec, "source" => "audio_editor" }
        )
        render json: { ok: true, message: "added to lane '#{lane.name}'", item_id: item.id }
      else
        render json: { error: "unknown target '#{params[:to]}' — use radio_break or playlist" }, status: :unprocessable_entity
      end
    end

    # POST /trip/audio_editor/clips — {source_id, in, out, name?}
    def create_clip
      source = AE::Source.active.find(params[:source_id])
      clip = AE::Clip.create!(
        parent_id: source.id,
        name: params[:name].presence || "#{source.name} #{params[:in].to_f.round(2)}–#{params[:out].to_f.round(2)}",
        data: { "in_sec" => params[:in].to_f.round(4), "out_sec" => params[:out].to_f.round(4) }
      )
      render json: clip.as_json_summary, status: :created
    end

    # PATCH /trip/audio_editor/clips/:id — {name?, in?, out?}
    def update_clip
      clip = AE::Clip.active.find(params[:id])
      clip.name = params[:name].to_s[0, 120] if params[:name].present?
      clip.in_sec = params[:in].to_f.round(4) if params.key?(:in)
      clip.out_sec = params[:out].to_f.round(4) if params.key?(:out)
      clip.save!
      render json: clip.as_json_summary
    end

    # DELETE /trip/audio_editor/clips/:id
    def destroy_clip
      AE::Clip.active.find(params[:id]).soft_delete!
      head :no_content
    end

    # POST /trip/audio_editor/sequences — {name?}
    def create_sequence
      seq = AE::Sequence.create!(name: params[:name].presence || "sequence #{AE::Sequence.active.count + 1}", data: { "items" => [] })
      render json: seq.as_json_summary, status: :created
    end

    # PATCH /trip/audio_editor/sequences/:id — {name?, crossfade_sec?, items?}
    def update_sequence
      seq = AE::Sequence.active.find(params[:id])
      seq.name = params[:name].to_s[0, 120] if params[:name].present?
      seq.crossfade_sec = params[:crossfade_sec].to_f.clamp(0.0, 30.0) if params.key?(:crossfade_sec)
      seq.items = item_params if params.key?(:items)
      seq.save!
      render json: seq.as_json_summary
    end

    # DELETE /trip/audio_editor/sequences/:id
    def destroy_sequence
      AE::Sequence.active.find(params[:id]).soft_delete!
      head :no_content
    end

    # POST /trip/audio_editor/renders — {sequence_id} | {clip_ids[], stitch?, name?}; {format}
    def create_render
      if params[:sequence_id].present?
        seq = AE::Sequence.active.find(params[:sequence_id])
        outputs = AE::Plan.from_sequence(seq)
        label = seq.name
      else
        ids = Array(params[:clip_ids]).map(&:to_s)
        clips = AE::Clip.active.where(id: ids).sort_by { |c| ids.index(c.id) }
        outputs = AE::Plan.from_clips(clips, stitch: params[:stitch].to_s == "true", name: params[:name])
        label = outputs.size == 1 ? outputs.first["name"] : "#{outputs.size} clips"
      end
      render json: queue_render(outputs, label).as_json_summary, status: :accepted
    end

    # GET /trip/audio_editor/renders/:id
    def show_render
      render json: AE::Render.active.find(params[:id]).as_json_summary
    end

    private

    def attach_to_break(source)
      if params[:break_id].present?
        brk = Triptych::Radio::Break.active.find(params[:break_id])
        data = brk.data_hash.merge("asset_path" => source.file_path, "voice_stale" => false, "duration_sec" => source.duration_sec)
        data.delete("stale_asset_path")
        brk.update!(data: data)
        brk
      else
        Triptych::Radio::Break.create!(
          name: source.name[0, 120], frmt: "callsign", status: "draft", content: "",
          data: { "asset_path" => source.file_path, "duration_sec" => source.duration_sec,
                  "voice_stale" => false, "source" => "audio_editor" }
        )
      end
    end

    def find_source
      AE::Source.active.find(params[:id])
    end

    def queue_render(outputs, label)
      fmt = params[:format].to_s
      fmt = "mp3" unless AE::FORMATS.include?(fmt)
      render_rec = AE::Render.create!(
        name: label, status: "queued",
        data: { "audio_format" => fmt, "outputs" => outputs, "total" => outputs.size, "progress" => 0, "results" => [] }
      )
      Triptych::AudioEditorRenderJob.perform_later(render_rec.id)
      render_rec
    end

    def marker_params
      Array(params[:markers]).map { |m| m.permit(:id, :t, :label).to_h }
    end

    def item_params
      Array(params[:items]).map { |i| i.permit(:uid, :clip_id, :gain_db, :fade_in, :fade_out).to_h }
    end

    def upload_source(upload)
      ext = File.extname(upload.original_filename.to_s).downcase
      raise ArgumentError, "unsupported file type #{ext.inspect}" unless AE::ALLOWED_EXTENSIONS.include?(ext)
      raise ArgumentError, "file too large (max #{AE::MAX_UPLOAD_BYTES / 1_048_576} MB)" if upload.size > AE::MAX_UPLOAD_BYTES

      AE::DiskGuard.ensure_room!(upload.size)
      base = File.basename(upload.original_filename.to_s, ext)
      dest = AE.unique_path(AE.root.join(AE::SOURCE_DIR), base, ext)
      File.open(dest, File::WRONLY | File::CREAT | File::EXCL, 0o644) { |f| IO.copy_stream(upload.tempfile, f) }
      info = AE::Probe.call(dest)
      unless info
        File.delete(dest) # our own just-written upload, never a pre-existing file
        raise ArgumentError, "not a decodable audio file"
      end

      AE::Source.create!(
        name: base.tr("_", " ")[0, 120], frmt: ext.delete("."), status: "ready",
        data: { "file_path" => dest.relative_path_from(AE.root).to_s, "duration_sec" => info[:duration_sec],
                "origin" => "upload", "size_bytes" => dest.size, "markers" => [] }
      )
    end

    def library_source(profile_id)
      profile = AudioProfiler::AudioProfile.find(profile_id)
      existing = AE::Source.active.detect { |s| s.audio_profile_id.to_i == profile.id }
      return existing if existing

      path = AE.resolve(profile.file_path)
      raise ArgumentError, "audio file is not available on disk" unless path.file?

      info = AE::Probe.call(path) or raise ArgumentError, "not a decodable audio file"
      AE::Source.create!(
        name: (profile.title.presence || path.basename(".*").to_s)[0, 120], frmt: path.extname.delete("."), status: "ready",
        data: { "file_path" => profile.file_path, "duration_sec" => info[:duration_sec], "origin" => "library",
                "audio_profile_id" => profile.id, "size_bytes" => path.size, "markers" => [] }
      )
    end

    def state_json
      sources = AE::Source.active.to_a.sort_by(&:created_at).reverse
      {
        sources: sources.map(&:as_json_summary),
        clips: AE::Clip.active.order(:created_at).map(&:as_json_summary),
        sequences: AE::Sequence.active.order(:created_at).map(&:as_json_summary),
        renders: AE::Render.active.order(created_at: :desc).limit(15).map(&:as_json_summary),
        lanes: Triptych::Playlists::Lane.active.ordered.map { |l| { id: l.id, name: l.name } },
        free_mb: (AE::DiskGuard.free_bytes.to_i / 1_048_576)
      }
    end
  end
end
