# frozen_string_literal: true

module Triptych
  module Production
    # Scaffolds a `Triptych::Take` into a live REAPER project (TAP-023):
    #   1. Sets REAPER BPM & time signature from `Take`
    #   2. Stamps named REAPER project markers for each `Take#sections`
    #   3. Creates role-named tracks for `Take#stems` and places audio files
    #      non-destructively via `InsertMediaOnTrack`
    class ProjectScaffolder
      def initialize(bridge:)
        @bridge = bridge
      end

      def scaffold_take!(take)
        raise ArgumentError, "Take is required" unless take

        bpm = (take.bpm || 120.0).to_f
        time_sig = (take.respond_to?(:time_signature) && take.time_signature.presence) || "4/4"
        num, den = time_sig.to_s.split("/").map(&:to_i)
        num = 4 if num <= 0
        den = 4 if den <= 0

        @bridge.call("SetTempo", bpm)
        @bridge.call("SetTempoTimeSigMarker", 0, 0.0, 0, -1, bpm, num, den, false)

        markers_created = 0
        sections = take.respond_to?(:sections) ? take.sections.order(:position, :id).to_a : []
        sections.each_with_index do |sec, idx|
          pos_sec = if sec.respond_to?(:start_time) && sec.start_time
                      sec.start_time.to_f
                    elsif sec.respond_to?(:start_sec) && sec.start_sec
                      sec.start_sec.to_f
                    else
                      idx * 16.0
                    end
          label = (sec.respond_to?(:label) && sec.label.presence) || (sec.respond_to?(:kind) && sec.kind.presence) || "Section #{idx + 1}"
          @bridge.call("AddProjectMarker2", 0, false, pos_sec, 0.0, label.to_s, idx + 1, 0)
          markers_created += 1
        end

        existing_tracks = fetch_track_map
        stems = take.respond_to?(:stems) ? take.stems.to_a : []
        tracks_created = []
        stems_inserted = []

        if stems.any?
          stems.each do |stem|
            role_name = (stem.respond_to?(:role) && stem.role.presence) || (stem.respond_to?(:bus) && stem.bus.presence) || "Stem"
            tname = role_name.to_s.tr("_", " ").split.map(&:capitalize).join(" ")
            t_idx = existing_tracks[tname.downcase]
            if t_idx.nil?
              t_idx = @bridge.call("CountTracks", 0).to_i
              @bridge.call("InsertTrackAtIndex", t_idx, true)
              @bridge.call("GetSetMediaTrackInfo_String", t_idx, "P_NAME", tname, true)
              existing_tracks[tname.downcase] = t_idx
              tracks_created << tname
            end

            path = stem.respond_to?(:file_path) ? stem.file_path : nil
            if path.present?
              @bridge.call("InsertMediaOnTrack", t_idx, path.to_s, 0.0)
              stems_inserted << { track: tname, path: path.to_s }
            end
          end
        elsif take.respond_to?(:master_path) && take.master_path.present?
          tname = "Master Reference"
          t_idx = existing_tracks[tname.downcase]
          if t_idx.nil?
            t_idx = @bridge.call("CountTracks", 0).to_i
            @bridge.call("InsertTrackAtIndex", t_idx, true)
            @bridge.call("GetSetMediaTrackInfo_String", t_idx, "P_NAME", tname, true)
            tracks_created << tname
          end
          @bridge.call("InsertMediaOnTrack", t_idx, take.master_path.to_s, 0.0)
          stems_inserted << { track: tname, path: take.master_path.to_s }
        end

        {
          ok: true,
          take_id: take.id,
          bpm: bpm,
          time_signature: "#{num}/#{den}",
          markers_created: markers_created,
          tracks_created: tracks_created,
          stems_inserted: stems_inserted
        }
      end

      private

      def fetch_track_map
        raw = @bridge.call("GetAllTracksInfo")
        tracks = raw.is_a?(Hash) ? Array(raw["tracks"] || raw[:tracks]) : Array(raw)
        tracks.each_with_object({}) do |t, h|
          h[(t["name"] || t[:name]).to_s.strip.downcase] = (t["index"] || t[:index]).to_i
        end
      rescue StandardError
        {}
      end
    end
  end
end
