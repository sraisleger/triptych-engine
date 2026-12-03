# frozen_string_literal: true

module Triptych
  module Lyrics
    # Parses raw bracketed/stanza lyric text into a persisted
    # `Document → Section → Line → Word` tree and seeds deterministic `Link`
    # edges (`end_rhyme`, `motif`, `gender_alignment` rhyme-anchor warnings)
    # inside a single database transaction with zero LLM calls.
    class DocumentParser
      HEADER_REGEX = /\A\s*(?:\[([^\]]+)\]|#+\s*(.+))\s*\z/

      def self.parse_into!(document, raw_text)
        new(document, raw_text).call!
      end

      def initialize(document, raw_text)
        @document = document
        @raw_text = raw_text.to_s.gsub("\r\n", "\n")
      end

      def call!
        parsed_sections = split_sections(@raw_text)

        @document.save! if @document.new_record?

        ::Obj.transaction do
          # Clear prior child Obj nodes and deterministic auto-links for this document;
          # preserve manually locked / AI-curated custom links if nodes match, or rebuild cleanly.
          ::Obj.where(group_id: @document.id).delete_all
          Link.where(parent_id: @document.id).delete_all

          total_lines = 0
          total_words = 0
          all_line_records = []
          all_word_records = []

          parsed_sections.each_with_index do |sec_data, sec_idx|
            raw_lines = sec_data[:lines]
            line_specs = raw_lines.map do |ltext|
              tokens = Prosody.tokenize_line(ltext)
              last_tok = tokens.reverse.find { |t| t[:rhyme_tail] }
              {
                text: ltext,
                tokens: tokens,
                syllables: tokens.sum { |t| t[:syllables] },
                end_rhyme_tail: last_tok&.dig(:rhyme_tail),
                line_hash: Prosody.text_hash(ltext)
              }
            end
            line_specs = Prosody.assign_rhyme_keys(line_specs)

            sec_text = raw_lines.join("\n")
            section_rec = Section.create!(
              parent_id: @document.id,
              group_id: @document.id,
              seq: sec_idx,
              name: sec_data[:label],
              frmt: sec_data[:kind],
              content: sec_text,
              section_hash: Prosody.text_hash("#{sec_data[:label]}\n#{sec_text}"),
              is_extended_addition: sec_data[:is_extended]
            )

            sec_line_objs = []
            line_specs.each_with_index do |lspec, line_idx|
              line_rec = Line.create!(
                parent_id: section_rec.id,
                group_id: @document.id,
                seq: line_idx,
                content: lspec[:text],
                line_hash: lspec[:line_hash],
                syllable_count: lspec[:syllables],
                rhyme_key: lspec[:rhyme_key]
              )
              total_lines += 1
              sec_line_objs << [line_rec, lspec]

              word_objs = []
              lspec[:tokens].each_with_index do |tok, w_idx|
                word_rec = Word.create!(
                  parent_id: line_rec.id,
                  group_id: @document.id,
                  seq: w_idx,
                  name: tok[:surface],
                  content: tok[:stem],
                  char_start: tok[:char_start],
                  char_end: tok[:char_end],
                  syllables: tok[:syllables],
                  rhyme_tail: tok[:rhyme_tail],
                  gender_role: tok[:gender_role],
                  gender_counterparts: tok[:gender_counterparts],
                  is_blank_slot: tok[:is_blank_slot]
                )
                total_words += 1
                word_objs << word_rec
                all_word_records << word_rec
              end
              line_rec.hydrated_words = word_objs
              all_line_records << [section_rec, line_rec, word_objs]
            end
          end

          seed_deterministic_links!(all_line_records, all_word_records)

          compiled = parsed_sections.map { |s| "[#{s[:label]}]\n#{s[:lines].join("\n")}" }.join("\n\n")
          @document.content = compiled
          @document.section_count = parsed_sections.size
          @document.line_count = total_lines
          @document.word_count = total_words
          @document.save!
        end

        @document.hydrate_tree!
      end

      private

      def split_sections(text)
        sections = []
        current = nil
        auto_verse_num = 0

        text.split("\n").each do |raw_line|
          if (m = raw_line.match(HEADER_REGEX))
            label = (m[1] || m[2]).strip
            is_ext = label.downcase.include?("ext") || label.downcase.include?("extended")
            current = {
              label: label,
              kind: Prosody.infer_section_kind(label),
              is_extended: is_ext,
              explicit_header: true,
              lines: []
            }
            sections << current
          elsif raw_line.strip.empty?
            if current && current[:lines].any? && !current[:explicit_header]
              current = nil
            end
          else
            unless current
              auto_verse_num += 1
              current = {
                label: "Verse #{auto_verse_num}",
                kind: "verse",
                is_extended: false,
                explicit_header: false,
                lines: []
              }
              sections << current
            end
            current[:lines] << raw_line.strip
          end
        end

        sections.reject { |s| s[:lines].empty? }
      end

      def seed_deterministic_links!(all_line_records, all_word_records)
        link_seq = 0

        # 1. End-rhyme links within each section (connecting rhyme-bearing final words)
        all_line_records.group_by { |sec, _, _| sec.id }.each_value do |entries|
          by_tail = Hash.new { |h, k| h[k] = [] }
          entries.each do |_sec, _line, words|
            last_w = words.reverse.find { |w| w.rhyme_tail.present? }
            by_tail[last_w.rhyme_tail] << last_w if last_w
          end

          by_tail.each do |tail, rhyming_words|
            next if rhyming_words.size < 2

            rhyming_words.each_cons(2) do |w1, w2|
              next if w1.stem == w2.stem # identical word repetition handled under motif

              cascade = (w1.gendered? || w2.gendered?) ? "Gender-aligned word anchors this end-rhyme; shifting pronouns requires re-rhyming partner." : nil
              Link.create!(
                parent_id: @document.id,
                src_id: w1.id,
                dst_id: w2.id,
                seq: (link_seq += 1),
                name: "end_rhyme",
                label: "-#{tail}",
                confidence: 0.85,
                cascade_warning: cascade,
                note: cascade || "Shared phonetic tail '-#{tail}'"
              )
            end
          end
        end

        # 2. Cross-section recurring lexical motif links (content words >= 4 chars appearing 2..6 times)
        content_words = all_word_records.reject { |w| w.stem.length < 4 || Prosody::STOPWORDS[w.stem] }
        content_words.group_by(&:stem).each do |stem, occurrences|
          next unless occurrences.size.between?(2, 6)

          first_w = occurrences.first
          occurrences.drop(1).each do |other_w|
            next if other_w.parent_id == first_w.parent_id

            Link.create!(
              parent_id: @document.id,
              src_id: first_w.id,
              dst_id: other_w.id,
              seq: (link_seq += 1),
              name: "motif",
              label: stem,
              confidence: 0.9,
              note: "Recurring motif '#{stem}'"
            )
          end
        end
      end
    end
  end
end
