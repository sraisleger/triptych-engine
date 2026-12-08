# frozen_string_literal: true

module Triptych
  module Storyboard
    # Background animatic render with JSON status file progress (no cable in
    # VAMP — the UI polls). Safe re-render: output written to a temp path and
    # atomically moved over any prior export only on success.
    class AnimaticExportJob < ApplicationJob
      queue_as :default

      def perform(scene_id)
        scene = Triptych::Storyboard::Scene.active.find(scene_id)
        status_path = status_file(scene)
        write_status(status_path, "rendering", 0.0)

        segments = Animatic::Segments.for_scene(scene)
        raise Triptych::Error, "no approved frames with ready plates — nothing to render" if segments.empty?

        item = scene.board&.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == scene.song_key }
        audio_rel = Animatic::Segments.audio_for(item)
        audio_path = audio_rel && Rails.root.join(audio_rel).to_s

        out_dir = Rails.root.join(Triptych::Storyboard.storage_root, "exports")
        FileUtils.mkdir_p(out_dir)
        final = out_dir.join("#{scene.board.realm}-#{scene.song_key}.mp4")
        tmp_out = out_dir.join(".#{scene.board.realm}-#{scene.song_key}.rendering.mp4")

        Animatic::Exporter.new.render(
          segments:, audio_path:, out_path: tmp_out.to_s,
          progress: ->(frac) { write_status(status_path, "rendering", frac.round(2)) }
        )
        FileUtils.mv(tmp_out, final)
        write_status(status_path, "ready", 1.0, file: final.relative_path_from(Rails.root).to_s)
      rescue => e
        write_status(status_path, "failed", 0.0, error: e.message)
        raise
      end

      def self.status_file(scene)
        Rails.root.join("tmp", "animatic-status-#{scene.id}.json")
      end

      def status_file(scene) = self.class.status_file(scene)

      def write_status(path, state, progress, extra = {})
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, JSON.generate({ state:, progress:, updated_at: Time.current.iso8601 }.merge(extra)))
      end
    end
  end
end
