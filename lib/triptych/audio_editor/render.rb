# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module AudioEditor
    # One background ffmpeg job. status: queued | running | done | failed.
    # data → format, outputs[{name, items[{source_id,in,out,gain_db,fade_in,fade_out}], crossfade}],
    #        results[{name, source_id}], progress, total, error
    class Render < ::Obj
      STATUSES = %w[queued running done failed].freeze

      data_attr :audio_format, default: "mp3"
      data_attr :progress, default: 0
      data_attr :total, default: 0
      data_attr :error

      def outputs
        Array(read_data("outputs", [])).map { |o| o.to_h.deep_stringify_keys }
      end

      def results
        Array(read_data("results", []))
      end

      def finished?
        %w[done failed].include?(status)
      end

      def as_json_summary
        {
          id: id, name: name, status: status, format: audio_format, progress: progress, total: total,
          error: error, results: results, created_at: created_at
        }
      end
    end
  end
end
