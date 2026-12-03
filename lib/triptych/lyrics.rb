# frozen_string_literal: true

module Triptych
  # Hierarchical Lyric Studio domain:
  #   Document (canonical | alt | ext | draft per Work)
  #     └─ Section (intro | verse | pre_chorus | chorus | bridge | hook | outro…)
  #          └─ Line (syllable_count, stress_pattern, rhyme_key, line_hash)
  #               └─ Word (surface, stem, syllables, rhyme_tail, gender_role)
  #   Link (< Conx: end_rhyme | internal_rhyme | motif | entity_ref | gender_alignment | callback)
  module Lyrics
    VERSION_KINDS = %w[canonical alt ext draft].freeze
    SECTION_KINDS = %w[intro verse pre_chorus chorus hook bridge interlude refrain outro coda].freeze
    LINK_KINDS    = %w[end_rhyme internal_rhyme motif entity_ref gender_alignment callback alliteration].freeze
  end
end
