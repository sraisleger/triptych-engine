# frozen_string_literal: true

require "fileutils"

module Triptych
  module Production
    # Executes a `Vybz::Recipe` against a `Triptych::Take` and a live/fake
    # Scythe bridge with step-by-step short-circuiting and trace capture (TAP-030).
    class RecipeRunner
      def initialize(bridge:, workflow_slug: "workflow")
        @bridge = bridge
        @workflow_slug = workflow_slug.to_s
      end

      def run!(recipe, take:, force_overwrite: false, last_run_at: nil)
        require "vybz/recipe"
        recipe.validate!
        raise ArgumentError, "Take is required" unless take

        traces = []
        rpp_path = nil
        render_path = nil
        qc_result = nil

        recipe.steps.each_with_index do |step, idx|
          t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
          op = step["op"].to_s

          res = case op
                when "project_init"     then run_project_init(step, take)
                when "import_stems"     then run_import_stems(step, take)
                when "gain_stage_lufs"  then run_gain_stage_lufs(step)
                when "apply_preset"     then run_apply_preset(step)
                when "create_bus_send"  then run_create_bus_send(step)
                when "agent_checkpoint" then run_agent_checkpoint(step)
                when "save_rpp"
                  rpp_path = interpolate_path(step["path"], take)
                  Governance.check_rpp_overwrite!(rpp_path, last_run_at: last_run_at, force_overwrite: force_overwrite)
                  run_save_rpp(rpp_path)
                when "render_master"
                  out = run_render_master(step, take)
                  render_path = out[:render_path]
                  qc_result = out[:qc]
                  out
                else
                  { ok: false, error: "Unsupported op: #{op}" }
                end

          ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0) * 1000).round(1)
          traces << { "step" => idx, "op" => op, "duration_ms" => ms, "result" => res }

          unless res[:ok]
            return { ok: false, failed_step: op, error: res[:error], step_traces: traces, rpp_path: rpp_path }
          end
        end

        {
          ok: true,
          step_traces: traces,
          rpp_path: rpp_path,
          render_path: render_path,
          qc: qc_result
        }
      rescue Governance::GuardrailError => e
        { ok: false, failed_step: "governance", error: e.message, step_traces: traces, rpp_path: rpp_path }
      end

      private

      def run_project_init(step, take)
        bpm = step["bpm"].to_s.include?("{{") ? (take.bpm || 120.0).to_f : (step["bpm"] || take.bpm || 120.0).to_f
        tsig = step["time_signature"].presence || (take.respond_to?(:time_signature) && take.time_signature.presence) || "4/4"
        num, den = tsig.split("/").map(&:to_i)
        num = 4 if num <= 0
        den = 4 if den <= 0

        @bridge.call("SetTempo", bpm)
        @bridge.call("SetTempoTimeSigMarker", 0, 0.0, 0, -1, bpm, num, den, false)

        markers = 0
        if step["markers_from"].to_s == "take_sections" && take.respond_to?(:sections)
          take.sections.order(:position, :id).each_with_index do |sec, idx|
            pos = sec.respond_to?(:start_time) ? sec.start_time.to_f : (idx * 16.0)
            lbl = (sec.respond_to?(:label) && sec.label.presence) || sec.kind.to_s
            @bridge.call("AddProjectMarker2", 0, false, pos, 0.0, lbl, idx + 1, 0)
            markers += 1
          end
        end

        { ok: true, bpm: bpm, time_signature: "#{num}/#{den}", markers: markers }
      end

      def run_import_stems(step, take)
        role_map = step["role_map"] || {}
        track_map = fetch_track_map
        stems = take.respond_to?(:stems) ? take.stems.to_a : []
        inserted = []

        stems.each do |stem|
          raw_role = (stem.respond_to?(:role) && stem.role.presence) || (stem.respond_to?(:bus) && stem.bus.presence) || "stem"
          target_name = (role_map[raw_role.to_s] || raw_role).to_s.tr("_", " ").split.map(&:capitalize).join(" ")
          t_idx = ensure_track(target_name, track_map)
          if stem.respond_to?(:file_path) && stem.file_path.present?
            @bridge.call("InsertMediaOnTrack", t_idx, stem.file_path.to_s, 0.0)
            inserted << { track: target_name, path: stem.file_path.to_s }
          end
        end

        if inserted.empty? && take.respond_to?(:master_path) && take.master_path.present?
          t_idx = ensure_track("Master Reference", track_map)
          @bridge.call("InsertMediaOnTrack", t_idx, take.master_path.to_s, 0.0)
          inserted << { track: "Master Reference", path: take.master_path.to_s }
        end

        { ok: true, inserted: inserted }
      end

      def run_gain_stage_lufs(step)
        targets = step["targets"] || {}
        track_map = fetch_track_map
        adjusted = []

        targets.each do |role, target_lufs|
          t_idx = find_track_index(role, track_map)
          next unless t_idx

          loud = safe_call("TakeLoudness", t_idx, 0)
          measured = loud.is_a?(Hash) ? (loud["lufs_integrated"] || loud[:lufs_integrated]) : nil
          if measured && measured.to_f > -60.0
            delta_db = target_lufs.to_f - measured.to_f
            delta_db = [[-12.0, delta_db].max, 12.0].min
            gain_mul = 10.0**(delta_db / 20.0)
            safe_call("SetMediaItemInfo_Value", t_idx, 0, "D_VOL", gain_mul)
            adjusted << { role: role, track_index: t_idx, measured_lufs: measured.to_f.round(2), delta_db: delta_db.round(2) }
          else
            adjusted << { role: role, track_index: t_idx, skipped: "no_loudness_reading" }
          end
        end

        { ok: true, adjusted: adjusted }
      end

      def run_apply_preset(step)
        preset = StudioPreset.find_by_slug_or_id(step["preset"])
        return { ok: false, error: "Preset not found: #{step['preset']}" } unless preset

        target = step["track"].to_s == "master" ? -1 : (step["track_role"] || step["track"] || preset.target_role)
        track_map = fetch_track_map
        t_idx = target == -1 ? -1 : find_track_index(target, track_map)
        return { ok: true, skipped: "track_not_present:#{target}" } if t_idx.nil?

        res = preset.apply_to_track!(@bridge, t_idx, mode: (step["mode"] || "replace").to_sym, param_overrides: step["param_overrides"] || {})
        { ok: true }.merge(res)
      end

      def run_create_bus_send(step)
        bus_name = step["bus_name"].to_s
        track_map = fetch_track_map
        bus_idx = ensure_track(bus_name, track_map)
        send_db = (step["send_db"] || -14.0).to_f
        send_vol = 10.0**(send_db / 20.0)

        sent_from = []
        Array(step["from_roles"]).each do |role|
          src_idx = find_track_index(role, track_map)
          next unless src_idx

          send_idx = @bridge.call("CreateTrackSend", src_idx, bus_idx).to_i
          @bridge.call("SetTrackSendInfo_Value", src_idx, 0, send_idx, "D_VOL", send_vol) if send_idx >= 0
          sent_from << role.to_s
        end

        if step["preset"].present? && (p = StudioPreset.find_by_slug_or_id(step["preset"]))
          p.apply_to_track!(@bridge, bus_idx, mode: :replace)
        end

        { ok: true, bus: bus_name, bus_index: bus_idx, from_roles: sent_from, send_db: send_db }
      end

      def run_agent_checkpoint(step)
        return { ok: true, skipped: true } unless step["enabled"]

        Governance.check_agent_drift!(step)
        { ok: true, checked: true, max_adjust_db: step["max_adjust_db"] }
      end

      def run_save_rpp(path)
        FileUtils.mkdir_p(File.dirname(path))
        @bridge.call("Main_SaveProjectEx", 0, path, 0)
        { ok: true, rpp_path: path }
      end

      def run_render_master(step, take)
        fmt = (step["format"] || "flac").to_s
        out_dir = File.join("storage", "productions", @workflow_slug)
        FileUtils.mkdir_p(out_dir)
        work_slug = take.respond_to?(:work) && take.work ? take.work.slug : "work"
        render_path = File.join(out_dir, "#{work_slug}_#{take.id}_master.#{fmt}")

        safe_call("GetSetProjectInfo_String", 0, "RENDER_FILE", out_dir, true)
        safe_call("GetSetProjectInfo_String", 0, "RENDER_PATTERN", "#{work_slug}_#{take.id}_master", true)
        safe_call("Main_OnCommand", 42230, 0) # File: Render project, using the most recent render settings

        qc_cfg = step["qc"] || {}
        {
          ok: true,
          render_path: render_path,
          qc: { "target_lufs" => qc_cfg["target_lufs"] || -14.0, "tolerance_lu" => qc_cfg["tolerance_lu"] || 1.5, "status" => "recorded" }
        }
      end

      def interpolate_path(template, take)
        work_slug = take.respond_to?(:work) && take.work ? take.work.slug : "work"
        raw = (template.presence || "storage/productions/{{workflow.slug}}/{{work.slug}}_{{take.id}}.RPP").to_s
        raw.gsub("{{workflow.slug}}", @workflow_slug)
           .gsub("{{work.slug}}", work_slug.to_s)
           .gsub("{{take.id}}", take.id.to_s)
      end

      def fetch_track_map
        raw = safe_call("GetAllTracksInfo")
        tracks = raw.is_a?(Hash) ? Array(raw["tracks"] || raw[:tracks]) : Array(raw)
        tracks.each_with_object({}) do |t, h|
          h[(t["name"] || t[:name]).to_s.strip.downcase] = (t["index"] || t[:index]).to_i
        end
      end

      def find_track_index(needle, track_map)
        k = needle.to_s.strip.downcase
        return track_map[k] if track_map.key?(k)

        match = track_map.find { |name, _| name.include?(k) || k.include?(name) }
        match&.last
      end

      def ensure_track(name, track_map)
        existing = track_map[name.downcase]
        return existing if existing

        idx = @bridge.call("CountTracks", 0).to_i
        @bridge.call("InsertTrackAtIndex", idx, true)
        @bridge.call("GetSetMediaTrackInfo_String", idx, "P_NAME", name, true)
        track_map[name.downcase] = idx
        idx
      end

      def safe_call(fn, *args)
        @bridge.call(fn, *args)
      rescue StandardError
        nil
      end
    end
  end
end
