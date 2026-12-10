# frozen_string_literal: true

require "open-uri"
require "base64"

module Triptych
  module Storyboard
    # Launches generation for one plate (or finalizes it once Darkroom's
    # prediction completes). Self-re-enqueues with a short wait while the
    # prediction is active; gives up after MAX_POLLS so a wedged prediction
    # fails visibly rather than polling forever.
    class PlateJob < ApplicationJob
      queue_as :default

      POLL_INTERVAL = 5.seconds
      MAX_POLLS = 90 # ~7.5 minutes at the default interval

      def perform(plate_id, poll_count: 0)
        plate = Triptych::Storyboard::Plate.active.find_by(id: plate_id)
        return unless plate

        unless plate.prediction_id.present?
          # A plate without a prediction means the launch crashed or the
          # process died mid-generation. GeneratePlateJob only enqueues
          # polling after a successful launch, so there is no legitimate
          # pending-and-predictionless state — fail visibly rather than
          # polling forever (the editor auto-reloads while pending, so a
          # stuck-pending plate loops the UI indefinitely). Regenerating
          # from the editor is one click and keeps spend explicit.
          plate.update!(status: "failed", generation_meta: plate.generation_meta.merge("error" => "generation never launched — interrupted before the provider accepted it; generate again"))
          return
        end

        status, prediction = prediction_status(plate)
        case status
        when "succeeded"
          finalize(plate, prediction)
        when "failed", "canceled"
          plate.update!(status: "failed", generation_meta: plate.generation_meta.merge("error" => prediction_error(prediction)))
        else
          if poll_count >= MAX_POLLS
            plate.update!(status: "failed", generation_meta: plate.generation_meta.merge("error" => "generation timed out waiting for provider"))
          else
            self.class.set(wait: POLL_INTERVAL).perform_later(plate.id, poll_count: poll_count + 1)
          end
        end
      rescue => e
        plate&.update(status: "failed", generation_meta: plate.generation_meta.merge("error" => e.message))
        raise
      end

      private

      def prediction_status(plate)
        if defined?(::Darkroom::Prediction)
          pred = ::Darkroom::Prediction.find_by(id: plate.prediction_id)
          return ["failed", nil] unless pred
          [pred.status, pred]
        else
          res = Triptych::Adapters::MediaGen.prediction_status(plate.prediction_id)
          [res[:status] || res["status"], res]
        end
      end

      def prediction_error(prediction)
        return "prediction missing" unless prediction
        prediction.respond_to?(:error) ? prediction.error.to_s : prediction.inspect[0, 500]
      end

      # Copy the finished image into the plate's public storyboard directory
      # as WebP + thumb. Prefers Darkroom's locally-downloaded asset; falls
      # back to fetching the provider URL before it expires.
      def finalize(plate, prediction)
        src = local_asset_path(prediction) || download_output_to_tmp(prediction, plate)
        raise Triptych::Error, "no output image available for prediction" unless src

        scene = plate.frame.scene
        rel_dir = Triptych::Storyboard.storage_dir(scene.board.realm, scene.song_key)
        base = "gen-#{plate.id.first(8)}"
        image = PlateImage.convert_file(src, dest_dir_relative: rel_dir, base_name: base)

        plate.file_path = image.file_path
        plate.thumb_path = image.thumb_path
        plate.width = image.width
        plate.height = image.height
        plate.status = "ready"
        plate.generation_meta = plate.generation_meta.merge("finalized_at" => Time.current.iso8601)
        plate.save!
        plate.frame.activate_plate!(plate) if plate.frame.active_plate&.frmt == "stub"
      end

      def local_asset_path(prediction)
        return nil unless prediction.respond_to?(:assets)
        asset = prediction.assets.detect { |a| a.metadata.is_a?(Hash) && a.metadata["local_path"].present? }
        path = asset&.metadata&.dig("local_path")
        path if path && File.exist?(path)
      end

      def download_output_to_tmp(prediction, plate)
        urls = output_urls(prediction)
        url = urls.find { |u| u.match?(/\.(png|jpe?g|webp)(\?|$)/i) } ||
              urls.find { |u| u.start_with?("data:image") } || urls.first
        return nil unless url

        tmp = Rails.root.join("tmp", "plate-#{plate.id}-download")
        if url.start_with?("data:")
          return nil unless write_data_uri(url, tmp)
        else
          URI.open(url, open_timeout: 15, read_timeout: 60) do |io|
            File.binwrite(tmp, io.read)
          end
        end
        tmp.to_s
      rescue OpenURI::HTTPError, SocketError, Net::OpenTimeout => e
        Rails.logger.warn("[Storyboard::PlateJob] output download failed: #{e.message}")
        nil
      end

      # OpenRouter image models return inline data URIs rather than URLs —
      # decode the base64 payload straight to disk.
      def write_data_uri(uri, tmp)
        match = uri.match(/\Adata:([^;,]+)?(;base64)?,(.+)\z/m)
        return false unless match

        data = match[2] ? Base64.decode64(match[3]) : URI.decode_www_form_component(match[3])
        return false if data.empty?

        File.binwrite(tmp, data)
        true
      end

      def output_urls(prediction)
        out = prediction.respond_to?(:output) ? prediction.output : nil
        case out
        when Array then out.flatten.compact
        when Hash then out.values.flatten.compact
        else Array(out).compact
        end.select { |u| u.is_a?(String) && (u.start_with?("http") || u.start_with?("data:image")) }
      end
    end
  end
end
