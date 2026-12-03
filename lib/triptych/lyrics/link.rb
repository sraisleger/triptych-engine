# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Lyrics
    # Typed relationship edge (`end_rhyme`, `internal_rhyme`, `motif`,
    # `entity_ref`, `gender_alignment`, `callback`, `alliteration`) connecting
    # two `Word`s or `Line`s inside a `Lyrics::Document` (`conxs` table).
    class Link < ::Obj.superclass.yield_self { ::Conx }
      data_attr :label, default: nil
      data_attr :confidence, default: 1.0
      data_attr :note, default: nil
      data_attr :cascade_warning, default: nil

      def kind
        name.presence || "end_rhyme"
      end

      def kind=(val)
        self.name = val.to_s
      end
    end
  end
end
