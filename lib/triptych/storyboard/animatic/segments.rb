# frozen_string_literal: true

module Triptych
  module Storyboard
    module Animatic
      # Builds exporter-ready segments from approved frames. Only approved
      # frames with ready active plates are renderable — same approved-only
      # contract as the player.
      module Segments
        module_function

        DEFAULT_HOLD_MS = 5_000

        def for_scene(scene)
          audio_ms = audio_duration_ms(scene)
          scene.frames.approved.sort_by { |f| f.in_ms.to_i }.filter_map do |frame|
            plate = frame.active_plate
            next unless plate&.ready? && plate.file_path.present?

            path = Rails.root.join(plate.file_path)
            next unless File.exist?(path)

            duration = frame.duration_ms
            # A frame without out_ms holds to the end of the soundtrack —
            # the honest reading of an open-ended span. Without audio we
            # fall back to a short default hold so exports never break.
            if duration.nil? || duration <= 0
              duration = audio_ms ? [audio_ms - frame.in_ms.to_i, 1].max : DEFAULT_HOLD_MS
            end

            {
              image_path: path.to_s,
              duration_ms: duration,
              motion: frame.motion.presence || "hold",
              intertitle: frame.caption.presence || scene.intertitle.presence,
              intertitle_in_ms: frame.intertitle_in_ms,
              intertitle_out_ms: frame.intertitle_out_ms,
              frame:
            }
          end
        end

        def audio_duration_ms(scene)
          item = scene.board&.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == scene.song_key }
          profile = item&.live_profile
          secs = profile&.acoustic_data&.dig("duration_sec") || profile&.source_meta&.dig("duration_sec")
          secs && (secs.to_f * 1000).round
        end

        def audio_for(item)
          return nil unless item
          path = item.live_profile&.file_path || item.file_path
          path if path && File.exist?(Rails.root.join(path))
        end
      end
    end
  end
end
