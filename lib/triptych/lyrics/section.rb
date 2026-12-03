# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Lyrics
    # Structural song section (`verse`, `chorus`, `bridge`, etc.) inside a
    # `Lyrics::Document` (`objs` table). Optionally links to an audio
    # `Triptych::Section` via `loc_id`.
    class Section < ::Obj
      attr_accessor :hydrated_lines

      data_attr :section_hash, default: nil
      data_attr :bar_count, default: nil
      data_attr :target_syllables_per_line, default: nil
      data_attr :is_extended_addition, default: false

      def section_kind
        frmt.presence || "verse"
      end

      def section_kind=(val)
        k = val.to_s.downcase
        self.frmt = SECTION_KINDS.include?(k) ? k : "verse"
      end

      def label
        name.presence || section_kind.tr("_", " ").capitalize
      end

      def label=(val)
        self.name = val.to_s
      end

      def triptych_section_id
        loc_id&.to_i
      end

      def triptych_section_id=(val)
        self.loc_id = val&.to_s
      end

      def lines
        @hydrated_lines || Line.active.where(parent_id: id).ordered.to_a
      end

      def total_syllables
        lines.sum { |l| l.syllable_count.to_i }
      end
    end
  end
end
