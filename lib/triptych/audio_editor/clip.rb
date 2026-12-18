# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module AudioEditor
    # A named in/out region of a source (parent_id → source). Non-destructive.
    class Clip < ::Obj
      data_attr :in_sec, default: 0.0
      data_attr :out_sec, default: 0.0

      validate :region_valid

      def source
        Triptych::AudioEditor::Source.active.find_by(id: parent_id)
      end

      def duration
        out_sec.to_f - in_sec.to_f
      end

      def as_json_summary
        { id: id, source_id: parent_id, name: name, in: in_sec.to_f, out: out_sec.to_f, duration: duration.round(4) }
      end

      private

      def region_valid
        errors.add(:base, "out must be after in") unless out_sec.to_f > in_sec.to_f
        errors.add(:base, "in must be >= 0") if in_sec.to_f.negative?
        dur = source&.duration_sec.to_f
        errors.add(:base, "region extends past end of source") if dur.positive? && out_sec.to_f > dur + 0.01
      end
    end
  end
end
