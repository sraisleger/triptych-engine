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

      # Public URL for browser playback — files live under public/.
      def stream_url
        path = file_path.to_s.sub(%r{\Apublic/}, "")
        "/" + path.split("/").map { |seg| ERB::Util.url_encode(seg) }.join("/")
      end
    end
  end
end
