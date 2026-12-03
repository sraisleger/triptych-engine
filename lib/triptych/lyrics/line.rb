# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Lyrics
    # Single lyric line inside a `Lyrics::Section` (`objs` table).
    class Line < ::Obj
      attr_accessor :hydrated_words

      data_attr :line_hash, default: nil
      data_attr :syllable_count, default: 0
      data_attr :stress_pattern, default: nil
      data_attr :rhyme_key, default: nil
      data_attr :bar_span, default: 1

      def text
        content.to_s
      end

      def text=(val)
        self.content = val.to_s
      end

      def words
        @hydrated_words || Word.active.where(parent_id: id).ordered.to_a
      end
    end
  end
end
