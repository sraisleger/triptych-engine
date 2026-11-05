module Triptych
  class AuditionsController < ApplicationController
    include Triptych::FfmpegHelper

    def show
      seam = Triptych::Seam.find(params[:seam_id])

      # Ensure bridge is rendered
      unless seam.bridge_path && File.exist?(seam.bridge_path)
        result = Triptych::Render::BridgeRenderer.render(seam)
        return head :not_found unless result[:path] && File.exist?(result[:path])
      end

      # Serve the bridge file directly — it's already a short fMP4 segment
      # For audition, we want a ~4s window normalized
      audition_path = audition_file_path(seam)

      unless File.exist?(audition_path)
        generate_audition(seam, audition_path)
      end

      if File.exist?(audition_path)
        send_file audition_path,
          type: "audio/mp4",
          disposition: "inline"
      else
        head :not_found
      end
    end

    private

    def audition_file_path(seam)
      dir = Rails.root.join("storage", "triptych", "auditions").to_s
      FileUtils.mkdir_p(dir)
      File.join(dir, "seam-#{seam.id}-audition.m4a")
    end

    def generate_audition(seam, output_path)
      return unless seam.bridge_path && File.exist?(seam.bridge_path)

      # Extract 4s from the center of the bridge, normalize volume
      cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-i", seam.bridge_path,
        "-vn",
        "-t", "4",
        "-af", "loudnorm=I=-16:TP=-1:LRA=11",
        "-c:a", "aac", "-b:a", "128k",
        "-f", "mp4",
        "-movflags", "+frag_keyframe+empty_moov+default_base_moof",
        output_path
      ]

      stdout, status = capture_ffmpeg(cmd)
      Rails.logger.warn("Audition generation failed: #{stdout}") unless status.success?
    end
  end
end
