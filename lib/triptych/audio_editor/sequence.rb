# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module AudioEditor
    # An ordered stitch of clips. items: [{uid, clip_id, gain_db, fade_in, fade_out}].
    # crossfade_sec > 0 overlaps adjacent items; 0 butt-joins them.
    class Sequence < ::Obj
      data_attr :crossfade_sec, default: 0.0

      def items
        Array(read_data("items", [])).map { |i| i.to_h.stringify_keys }
      end

      def items=(list)
        clip_ids = Array(list).map { |i| i.to_h.stringify_keys["clip_id"] }
        known = Triptych::AudioEditor::Clip.active.where(id: clip_ids).pluck(:id)
        clean = Array(list).filter_map do |i|
          i = i.to_h.stringify_keys
          next unless known.include?(i["clip_id"])

          {
            "uid" => i["uid"].presence || SecureRandom.hex(4),
            "clip_id" => i["clip_id"],
            "gain_db" => Float(i["gain_db"], exception: false)&.clamp(-40.0, 12.0) || 0.0,
            "fade_in" => Float(i["fade_in"], exception: false)&.clamp(0.0, 30.0) || 0.0,
            "fade_out" => Float(i["fade_out"], exception: false)&.clamp(0.0, 30.0) || 0.0
          }
        end
        write_data("items", clean)
      end

      def as_json_summary
        { id: id, name: name, items: items, crossfade_sec: crossfade_sec.to_f, updated_at: updated_at }
      end
    end
  end
end
