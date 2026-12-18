# frozen_string_literal: true

module Triptych
  module Playlists
    # One track in a playlist lane (`objs` table, STI). References the
    # multiplex catalog by file_path + audio_profile_id; `snapshot` carries
    # denormalized profiler metadata (bpm/key/energy/genres/moods/duration)
    # as fallback. Lane cards render LIVE profiler data first (operator decision
    # 2026-12-03); the snapshot backs title/duration and offline truth.
    class Item < ::Obj
      def lane
        Triptych::Playlists::Lane.find_by(id: parent_id)
      end

      def file_path
        read_data("file_path")
      end

      def audio_profile_id
        read_data("audio_profile_id")
      end

      def snapshot
        read_data("snapshot", {}) || {}
      end

      def reload
        remove_instance_variable(:@audio_profile) if defined?(@audio_profile)
        remove_instance_variable(:@live_profile) if defined?(@live_profile)
        super
      end

      def audio_profile
        return nil unless audio_profile_id
        @audio_profile ||= AudioProfiler::AudioProfile.find_by(id: audio_profile_id)
      end

      # Live profiler truth for this file — prefer the linked profile, else
      # the newest profile whose filename matches (handles the catalog move
      # public/catalog -> public/audio/catalog without re-adding items).
      def live_profile
        return @live_profile if defined?(@live_profile)
        @live_profile = begin
          prof = AudioProfiler::AudioProfile.find_by(id: audio_profile_id) if audio_profile_id.present?
          prof ||= AudioProfiler::AudioProfile
                     .where(status: "complete")
                     .where("file_path LIKE ?", "%#{File.basename(file_path.to_s)}")
                     .order(updated_at: :desc).first
          prof
        rescue StandardError
          nil
        end
      end

      # Snapshot-shaped metadata with current profiler truth overlaid. Manual
      # override entries are authoritative even when intentionally blank;
      # otherwise blank live values fall back to the frozen generation-time
      # snapshot so offline/provenance data still has a floor.
      def effective_snapshot
        snap = snapshot.to_h.deep_dup
        prof = live_profile
        return snap unless prof

        ac = prof.acoustic_data.to_h
        sem = prof.semantic_data.to_h
        acoustic_overrides = prof.manual_overrides.to_h.fetch("acoustic", {})
        semantic_overrides = prof.manual_overrides.to_h.fetch("semantic", {})

        snap["title"] = prof.title.presence || snap["title"]
        live_bpm = ac.key?("bpm") ? ac["bpm"] : ac.dig("rhythm", "bpm")
        snap["bpm"] = effective_value(live_bpm, snap["bpm"], acoustic_overrides.key?("bpm"))
        snap["time_signature"] = effective_value(ac["time_signature"], snap["time_signature"], acoustic_overrides.key?("time_signature"))
        snap["key"] = effective_value(ac["key"], snap["key"], false)
        snap["energy"] = effective_value(ac["energy"], snap["energy"], false)
        snap["genres"] = effective_value(sem["primary_genres"], snap["genres"], semantic_overrides.key?("primary_genres"))
        snap["moods"] = effective_value(sem["moods"], snap["moods"], semantic_overrides.key?("moods"))

        vocal = sem["vocal_profile"].is_a?(Hash) ? sem["vocal_profile"] : {}
        vocal_character = vocal.key?("character") ? vocal["character"] : sem["vocal_character"]
        snap["vocal_gender"] = effective_value(vocal["gender"], snap["vocal_gender"], semantic_overrides.key?("vocal_profile.gender"))
        snap["vocal_register"] = effective_value(vocal["register"], snap["vocal_register"], semantic_overrides.key?("vocal_profile.register"))
        snap["vocal_character"] = effective_value(vocal_character, snap["vocal_character"], semantic_overrides.key?("vocal_profile.character"))
        snap
      end

      # Public URL for browser playback — files live under public/.
      def stream_url
        path = file_path.to_s.sub(%r{\Apublic/}, "")
        "/" + path.split("/").map { |seg| ERB::Util.url_encode(seg) }.join("/")
      end

      private

      def effective_value(live_value, snapshot_value, overridden)
        return live_value if overridden

        live_value.presence || snapshot_value
      end
    end
  end
end
