# frozen_string_literal: true

module Triptych
  # RefreshLaneSnapshotsJob — re-sync frozen item snapshots from live profiles.
  # Runs inside the existing solid-queue process (no extra 4GB boot). Mostly
  # fallback-data hygiene now that lane cards render live profiler data first;
  # snapshots still back title/duration and offline truth.
  #
  # Enqueue: Triptych::RefreshLaneSnapshotsJob.perform_later
  class RefreshLaneSnapshotsJob < Triptych::ApplicationJob
    queue_as :default

    def perform
      refreshed = 0
      Triptych::Playlists::Item.active.find_each do |item|
        prof = item.live_profile
        next unless prof
        sem = prof.semantic_data.to_h
        ac = prof.acoustic_data.to_h
        vocal = sem["vocal_profile"].is_a?(Hash) ? sem["vocal_profile"] : {}
        bpm = ac.key?("bpm") ? ac["bpm"] : ac.dig("rhythm", "bpm")
        item.write_data("snapshot", item.snapshot.merge(
          "genres" => sem["primary_genres"],
          "moods" => sem["moods"],
          "vocal_gender" => vocal["gender"],
          "vocal_register" => vocal["register"],
          "vocal_character" => vocal["character"],
          "bpm" => bpm,
          "time_signature" => ac["time_signature"],
          "key" => ac["key"]
        ).compact)
        item.write_data("audio_profile_id", prof.id)
        item.save!
        refreshed += 1
      end
      Rails.logger.info "[RefreshLaneSnapshots] refreshed #{refreshed} item snapshots"
      refreshed
    end
  end
end
