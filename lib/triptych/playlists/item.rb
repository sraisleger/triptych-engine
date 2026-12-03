# frozen_string_literal: true

module Triptych
  module Playlists
    # One track in a playlist lane (`objs` table, STI). References the
    # multiplex catalog by file_path + audio_profile_id; `snapshot` carries
    # denormalized profiler metadata (bpm/key/energy/genres/moods/duration)
    # so lane rendering never needs joins, and the card stays truthful even
    # if the profile is later reanalyzed.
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

      # Public URL for browser playback — files live under public/.
      def stream_url
        path = file_path.to_s.sub(%r{\Apublic/}, "")
        "/" + path.split("/").map { |seg| ERB::Util.url_encode(seg) }.join("/")
      end
    end
  end
end
