# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module AudioEditor
    # An audio file the editor can cut from. Immutable: the file is never
    # modified. origin: upload | library (referenced in place) | render.
    #   data → file_path, duration_sec, origin, size_bytes, markers[{id,t,label}],
    #          render_id (when origin == render)
    class Source < ::Obj
      data_attr :file_path
      data_attr :duration_sec
      data_attr :origin, default: "upload"
      data_attr :size_bytes
      data_attr :render_id
      data_attr :audio_profile_id

      def markers
        Array(read_data("markers", [])).map { |m| m.to_h.stringify_keys }
      end

      def markers=(list)
        dur = duration_sec.to_f
        clean = Array(list).filter_map do |m|
          m = m.to_h.stringify_keys
          t = Float(m["t"], exception: false)
          next unless t && t >= 0
          next if dur.positive? && t > dur

          { "id" => m["id"].presence || SecureRandom.hex(4), "t" => t.round(4), "label" => m["label"].to_s[0, 60] }
        end
        write_data("markers", clean.sort_by { |m| m["t"] })
      end

      def clips
        Triptych::AudioEditor::Clip.active.where(parent_id: id).ordered
      end

      def absolute_path
        Triptych::AudioEditor.resolve(file_path)
      end

      def file_present?
        absolute_path.file?
      end

      def as_json_summary
        {
          id: id, name: name, origin: origin, duration_sec: duration_sec, markers: markers,
          present: file_present?, audio_url: "/trip/audio_editor/sources/#{id}/audio",
          created_at: created_at
        }
      end
    end
  end
end
