# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Lyrics
    # Surface/lexical word node inside a `Lyrics::Line` (`objs` table).
    class Word < ::Obj
      data_attr :char_start, default: 0
      data_attr :char_end, default: 0
      data_attr :syllables, default: 1
      data_attr :stress, default: nil
      data_attr :rhyme_tail, default: nil
      data_attr :gender_role, default: nil
      data_attr :gender_counterparts, default: nil
      data_attr :is_blank_slot, default: false
      data_attr :locked, default: false

      def surface
        name.to_s
      end

      def surface=(val)
        self.name = val.to_s
      end

      def stem
        content.to_s
      end

      def stem=(val)
        self.content = val.to_s
      end

      def gendered?
        !gender_role.nil? && !gender_role.to_s.empty?
      end
    end
  end
end
