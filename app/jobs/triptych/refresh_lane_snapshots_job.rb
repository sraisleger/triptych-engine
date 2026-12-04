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
        item.write_data("snapshot", item.snapshot.merge(
          "genres" => sem["primary_genres"],
          "moods" => sem["moods"],
          "vocal_gender" => sem.dig("vocal_profile", "gender"),
          "bpm" => ac.dig("rhythm", "bpm") || ac["bpm"],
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
