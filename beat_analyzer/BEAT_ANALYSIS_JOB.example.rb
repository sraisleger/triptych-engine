# 2026-06-14  Example ActiveJob for calling the beat-analysis sidecar from Rails.
# Drop this into your Rails app (e.g. app/jobs/beat_analysis_job.rb)
#
# Assumes the media_server/config/beat_analysis.rb client is on the load path
# or copied into your Rails lib/ directory.

require "json"

class BeatAnalysisJob < ApplicationJob
    queue_as :default

    # The BeatAnalysis module wraps Faraday calls to the Python sidecar.
    # Place media_server/config/beat_analysis.rb in your Rails load path
    # (e.g. lib/beat_analysis.rb) and require it.

    def perform(audio_path, catalog_entry_id = nil)
        require "beat_analysis" unless defined?(BeatAnalysis)

        unless File.exist?(audio_path)
            logger.error "[BeatAnalysisJob] File not found: #{audio_path}"
            return
        end

        unless BeatAnalysis.healthy?
            logger.error "[BeatAnalysisJob] Sidecar unavailable at #{BeatAnalysis::SIDECAR_URL}"
            return
        end

        result = BeatAnalysis.analyze(audio_path)
        json_path = BeatAnalysis.store_analysis(audio_path, result)

        # If you have a WallItem / Catalog model, attach the metadata here:
        # WallItem.find(catalog_entry_id).update!(beat_map: result) if catalog_entry_id

        logger.info "[BeatAnalysisJob] Done: #{json_path}"
        result
    rescue BeatAnalysis::Error => e
        logger.error "[BeatAnalysisJob] Failed: #{e.message}"
        raise # let ActiveJob retry
    end
end

# Usage from a Rails controller or another job:
#   BeatAnalysisJob.perform_later("/path/to/audio.mp3", wall_item.id)
