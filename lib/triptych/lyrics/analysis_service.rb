# frozen_string_literal: true

module Triptych
  module Lyrics
    # Batched, single-call-per-operation AI lyric service.
    #
    # Replaces `lyric_studio`'s per-word LLM calls with:
    #   1. `analyze_document!` — 1 call across dirty sections (cached via `last_analyzed_hash`),
    #      returning stress scans, semantic/slant `Link` edges, and `theme_tags`.
    #   2. `derive_alt_version!` — forks an `alt` Document (e.g. gender-alignment:
    #      `masc_to_fem`, `fem_to_masc`, `to_neutral`, or custom POV) in 1 holistic
    #      LLM pass that preserves syllable counts and re-rhymes affected anchor words,
    #      with a deterministic offline fallback when no LLM client is configured.
    #   3. `derive_ext_version!` — forks an `ext` Document adding new sections
    #      matched to the canonical song's meter, rhyme scheme, and motif vocabulary.
    #   4. `suggest_revisions` — 1 batched JSON call for blank-fills (`[___]`) and
    #      meter/rhyme alternatives.
    class AnalysisService
      include Triptych::LLM

      primary_llm :lyrics
      fallback_llm :nemotron_35_free

      attr_reader :llm_call_count

      def initialize(client: nil, model: nil)
        @client = client
        @model = model
        @llm_call_count = 0
      end

      def analyze_document!(document, controls: {}, force: false)
        document.hydrate_tree!
        compiled_text = document.to_markdown
        current_hash = Prosody.text_hash(compiled_text)

        if !force && document.last_analyzed_hash == current_hash
          return { cached: true, llm_calls: 0, document: document }
        end

        sys = Prompts.builder
                     .prompt(ANALYSIS_SYSTEM_PROMPT)
                     .with_controls(merged_controls(document, controls))
                     .with_skill_memory
                     .build

        payload = ask_json!(
          "Analyze this structured lyric document and return ONLY valid JSON:\n\n#{numbered_outline(document)}",
          system: sys
        )

        apply_analysis_payload!(document, payload, current_hash)
        { cached: false, llm_calls: 1, document: document.hydrate_tree!, payload: payload }
      end

      def derive_alt_version!(source_doc, alignment: "fem_to_masc", title_suffix: nil, notes: nil, controls: {}, allow_offline_fallback: true)
        source_doc.hydrate_tree!
        base_canonical_id = source_doc.canonical? ? source_doc.id : (source_doc.source_document_id || source_doc.id)

        gendered_summary = source_doc.gendered_words.map do |w|
          cascades = source_doc.cascade_impact_for(w.id).select { |c| c[:kind].include?("rhyme") }
          {
            surface: w.surface,
            stem: w.stem,
            role: w.gender_role,
            rhyme_partners: cascades.map { |c| c[:other_text] }.compact
          }
        end

        rewritten_markdown = nil
        change_notes = []

        if llm_available?
          sys = Prompts.builder
                       .prompt(ALT_VERSION_SYSTEM_PROMPT)
                       .with_controls(merged_controls(source_doc, controls))
                       .build

          user_msg = <<~PROMPT
            Source lyric ("#{source_doc.title}"):
            #{source_doc.to_markdown}

            Target alignment: #{alignment}
            Additional notes: #{notes || "Preserve exact section structure, syllable counts, and natural singing phrasing. Re-rhyme any line whose rhyme word shifts due to pronoun/gender changes."}
            Detected gendered tokens & rhyme anchors: #{gendered_summary.to_json}

            Return ONLY JSON:
            {
              "lyrics_markdown": "[Section]\\nline...",
              "summary": "short description of adjustments",
              "aligned_pairs": [{ "original": "...", "replacement": "...", "reason": "..." }]
            }
          PROMPT

          res = ask_json!(user_msg, system: sys)
          rewritten_markdown = res["lyrics_markdown"].presence
          change_notes = Array(res["aligned_pairs"])
          summary_text = res["summary"].presence
        elsif allow_offline_fallback
          rewritten_markdown, change_notes = deterministic_gender_transform(source_doc, alignment)
          summary_text = "Deterministic #{alignment.tr('_', ' ')} alignment (#{change_notes.size} token shift(s))"
        else
          raise Triptych::Error, "LLM client unavailable for derive_alt_version!"
        end

        rewritten_markdown ||= source_doc.to_markdown
        suffix = title_suffix || "Alt (#{alignment.tr('_', ' ')})"

        alt_doc = Document.create!(
          owner_id: source_doc.owner_id,
          alt_id: base_canonical_id,
          frmt: "alt",
          status: "draft",
          name: "#{source_doc.title} — #{suffix}",
          summary: summary_text || notes.to_s,
          variant_kind: "gender_alignment",
          target_gender: alignment.to_s,
          bpm: source_doc.bpm,
          musical_key: source_doc.musical_key,
          meter: source_doc.meter,
          theme_tags: source_doc.theme_tags,
          active_controls: merged_controls(source_doc, controls)
        )
        alt_doc.parse_content!(rewritten_markdown)
        stamp_alignment_links!(source_doc, alt_doc, change_notes)
        alt_doc.hydrate_tree!
      end

      def derive_ext_version!(source_doc, extra_sections: ["Verse 3", "Outro (Extended)"], notes: nil, controls: {}, allow_offline_fallback: true)
        source_doc.hydrate_tree!
        base_canonical_id = source_doc.canonical? ? source_doc.id : (source_doc.source_document_id || source_doc.id)

        extended_markdown = nil
        summary_text = nil

        if llm_available?
          sys = Prompts.builder
                       .prompt(EXT_VERSION_SYSTEM_PROMPT)
                       .with_controls(merged_controls(source_doc, controls))
                       .with_skill_memory
                       .build

          user_msg = <<~PROMPT
            Base song ("#{source_doc.title}", meter #{source_doc.meter}, BPM #{source_doc.bpm || 120}):
            #{source_doc.to_markdown}

            Compose an EXTENDED ('ext') arrangement adding these sections in musical order:
            #{Array(extra_sections).join(", ")}
            Notes: #{notes || "Match existing stanza line counts, syllable cadence, rhyme obliqueness, and recurring motifs. Prefix newly added section headers with '(Extended)' if needed."}

            Return ONLY JSON:
            {
              "lyrics_markdown": "full song markdown including both original and new sections in arrangement order",
              "added_sections": ["..."],
              "summary": "brief arrangement note"
            }
          PROMPT

          res = ask_json!(user_msg, system: sys)
          extended_markdown = res["lyrics_markdown"].presence
          summary_text = res["summary"].presence
        elsif allow_offline_fallback
          stubs = Array(extra_sections).map do |sec_label|
            label = sec_label.to_s.include?("Extended") ? sec_label : "#{sec_label} (Extended)"
            "[#{label}]\n[___] carry the echo forward\n[___] hold the line in time"
          end.join("\n\n")
          extended_markdown = "#{source_doc.to_markdown}\n\n#{stubs}"
          summary_text = "Extended scaffold (+#{Array(extra_sections).size} section(s))"
        else
          raise Triptych::Error, "LLM client unavailable for derive_ext_version!"
        end

        ext_doc = Document.create!(
          owner_id: source_doc.owner_id,
          alt_id: base_canonical_id,
          frmt: "ext",
          status: "draft",
          name: "#{source_doc.title} — Extended",
          summary: summary_text || "Extended arrangement (+#{Array(extra_sections).join(', ')})",
          variant_kind: "extended",
          bpm: source_doc.bpm,
          musical_key: source_doc.musical_key,
          meter: source_doc.meter,
          theme_tags: source_doc.theme_tags,
          active_controls: merged_controls(source_doc, controls)
        )
        ext_doc.parse_content!(extended_markdown || source_doc.to_markdown)
        mark_added_sections!(source_doc, ext_doc)
        ext_doc.hydrate_tree!
      end

      def suggest_revisions(document, goal:, section_id: nil, controls: {})
        document.hydrate_tree!
        target_secs = section_id ? document.sections.select { |s| s.id == section_id } : document.sections
        target_text = target_secs.map { |s| "[#{s.label}]\n#{s.lines.map(&:text).join("\n")}" }.join("\n\n")

        sys = Prompts.builder
                     .prompt("You are an expert songwriter and prosody editor. Propose concrete line/stanza options in a single batched JSON payload.")
                     .with_controls(merged_controls(document, controls))
                     .with_skill_memory
                     .build

        ask_json!(
          <<~PROMPT,
            Target lyrics (BPM: #{document.bpm || 120}, Meter: #{document.meter}):
            #{target_text}

            Revision goal: #{goal}

            Return ONLY JSON:
            {
              "suggestions": [
                { "section": "Verse 1", "line_index": 0, "original": "...", "candidates": ["...", "..."], "prosody_note": "..." }
              ]
            }
          PROMPT
          system: sys
        )
      end

      private

      ANALYSIS_SYSTEM_PROMPT = <<~SYS.freeze
        You are a musical prosody and narrative lyric analyst.
        In ONE structured JSON response, identify:
        1. `lines`: stress patterns (`/` stressed, `x` unstressed) and refined rhyme keys (`A`, `B`, ...) per `(section_seq, line_seq)`.
        2. `links`: cross-word/cross-line semantic and sonic links (`internal_rhyme`, `end_rhyme`, `motif`, `entity_ref`, `callback`).
        3. `theme_tags`: 3-6 concise lowercase thematic tags for catalog indexing.
        Return ONLY valid JSON:
        {
          "lines": [{"section_seq": 0, "line_seq": 0, "stress_pattern": "x / x / x /", "rhyme_key": "A"}],
          "links": [{"kind": "internal_rhyme", "src_stem": "harbor", "dst_stem": "armor", "note": "slant vowel+rhotic echo"}],
          "theme_tags": ["nocturne", "departure"]
        }
      SYS

      ALT_VERSION_SYSTEM_PROMPT = <<~SYS.freeze
        You are a master lyricist creating an alternate ('alt') version of a canonical song—most commonly for vocal/character gender-alignment or perspective shifts.
        CRITICAL CRAFT RULE: Never do naive find-and-replace if changing a gendered word breaks syllable count, idiom, or an end/internal rhyme! Rewrite affected couplets subtly so meter, natural phrasing, and rhymes remain seamless while staying faithful to the canonical imagery.
      SYS

      EXT_VERSION_SYSTEM_PROMPT = <<~SYS.freeze
        You are a master songwriter composing an extended ('ext') arrangement of an existing song.
        Keep all existing canonical sections intact unless smoothing a transition, and weave new sections so their syllable grid, rhyme scheme, and recurring motif words feel written in the exact same session.
      SYS

      def llm_available?
        return true if @client || Triptych::LLM.test_client

        defined?(::SavvyOpenrouter::Client) && ENV["OPENROUTER_API_KEY"].to_s != ""
      end

      def ask_json!(prompt, system:)
        session = Triptych::LLM.chat(model: @model, preset: :lyrics, client: @client)
        @llm_call_count += 1
        session.ask_json(prompt, system: system, temperature: 0.4)
      end

      def merged_controls(document, overrides)
        (document.active_controls || {}).merge((overrides || {}).transform_keys(&:to_s))
      end

      def numbered_outline(document)
        document.sections.map do |sec|
          lines = sec.lines.map do |ln|
            "  L#{ln.seq} (#{ln.syllable_count} syl): #{ln.text}"
          end.join("\n")
          "[S#{sec.seq}: #{sec.label} (#{sec.section_kind})]\n#{lines}"
        end.join("\n\n")
      end

      def apply_analysis_payload!(document, payload, content_hash)
        return unless payload.is_a?(Hash)

        ::Obj.transaction do
          sec_lookup = document.sections.index_by(&:seq)

          Array(payload["lines"]).each do |l_entry|
            sec = sec_lookup[l_entry["section_seq"].to_i]
            next unless sec

            ln = sec.lines.find { |l| l.seq == l_entry["line_seq"].to_i }
            next unless ln

            ln.stress_pattern = l_entry["stress_pattern"] if l_entry["stress_pattern"].present?
            ln.rhyme_key = l_entry["rhyme_key"] if l_entry["rhyme_key"].present?
            ln.save!
          end

          words_by_stem = document.all_words.group_by(&:stem)
          existing_pairs = document.links.each_with_object({}) { |lk, h| h[[lk.src_id, lk.dst_id, lk.kind]] = true }
          next_seq = (document.links.map(&:seq).compact.max || 0) + 1

          Array(payload["links"]).each do |lk_entry|
            kind = lk_entry["kind"].to_s
            kind = "end_rhyme" if kind == "slant_rhyme"
            next unless LINK_KINDS.include?(kind)

            src = words_by_stem[lk_entry["src_stem"].to_s.downcase]&.first
            dst = words_by_stem[lk_entry["dst_stem"].to_s.downcase]&.last
            next unless src && dst && src.id != dst.id
            next if existing_pairs[[src.id, dst.id, kind]]

            Link.create!(
              parent_id: document.id,
              src_id: src.id,
              dst_id: dst.id,
              seq: (next_seq += 1),
              name: kind,
              label: "#{src.stem}↔#{dst.stem}",
              confidence: 0.9,
              note: lk_entry["note"].to_s
            )
            existing_pairs[[src.id, dst.id, kind]] = true
          end

          if payload["theme_tags"].is_a?(Array) && payload["theme_tags"].any?
            document.theme_tags = (Array(document.theme_tags) + payload["theme_tags"].map(&:to_s)).uniq
          end
          document.last_analyzed_hash = content_hash
          document.save!
          document.sync_work_tags!
        end
      end

      def deterministic_gender_transform(source_doc, alignment)
        changes = []
        target_key = case alignment.to_s
        when /masc_to_fem|to_fem/ then :fem
        when /fem_to_masc|to_masc/ then :masc
        when /neutral/            then :neutral
        else :swap
        end

        out_sections = source_doc.sections.map do |sec|
          out_lines = sec.lines.map do |ln|
            rewritten = ln.text.gsub(/\b([A-Za-z']+)\b/) do |word_match|
              info = Prosody.gender_info(word_match.downcase)
              next word_match unless info

              rep = case target_key
              when :fem     then info[:fem]
              when :masc    then info[:masc]
              when :neutral then info[:neutral]
              when :swap    then info[:role] == "masc" ? info[:fem] : info[:masc]
              end
              next word_match unless rep

              cased = preserve_case(word_match, rep)
              changes << { "original" => word_match, "replacement" => cased, "reason" => alignment.to_s }
              cased
            end
            rewritten
          end
          "[#{sec.label}]\n#{out_lines.join("\n")}"
        end

        [out_sections.join("\n\n"), changes]
      end

      def preserve_case(source, replacement)
        return replacement.upcase if source == source.upcase && source.length > 1
        return replacement.capitalize if source[0] == source[0].upcase

        replacement
      end

      def stamp_alignment_links!(source_doc, alt_doc, change_notes)
        return if change_notes.empty?

        alt_doc.hydrate_tree!
        src_lines = source_doc.all_lines
        alt_lines = alt_doc.all_lines
        seq = (alt_doc.links.map(&:seq).compact.max || 0) + 1

        alt_lines.each_with_index do |alt_ln, idx|
          src_ln = src_lines[idx]
          next unless src_ln && src_ln.text != alt_ln.text

          shifted = alt_ln.words.find(&:gendered?) || alt_ln.words.last
          next unless shifted

          Link.create!(
            parent_id: alt_doc.id,
            src_id: shifted.id,
            dst_id: alt_ln.id,
            seq: (seq += 1),
            name: "gender_alignment",
            label: "aligned",
            confidence: 1.0,
            note: "Aligned from canonical: '#{src_ln.text}'"
          )
        end
      end

      def mark_added_sections!(source_doc, ext_doc)
        base_labels = source_doc.sections.map { |s| s.label.downcase }
        ext_doc.sections.each do |sec|
          next if base_labels.include?(sec.label.downcase) && !sec.is_extended_addition

          sec.is_extended_addition = true
          sec.save!
        end
      end
    end
  end
end
