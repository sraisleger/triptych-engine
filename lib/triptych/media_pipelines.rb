# frozen_string_literal: true

module Triptych
  # Cross-engine creative pipelines connecting `Triptych::{Lyrics, Prompts, Work, Take}`
  # to Darkroom via `Triptych::Adapters::MediaGen` (TAP-041).
  module MediaPipelines
    module_function

    # Vocal Stem -> Darkroom `transcriber` -> `Triptych::Lyrics::Document`
    def transcribe_stem_to_lyrics!(stem, work: nil, title: nil)
      audio_path = stem.respond_to?(:file_path) ? stem.file_path : stem.to_s
      res = Adapters::MediaGen.execute_tool(
        tool_slug: "transcriber",
        input: { "audio" => audio_path },
        caller_ref: { "engine" => "triptych", "pipeline" => "stem_to_lyrics", "work_id" => work&.id&.to_s }
      )
      text = extract_text(res)
      raise Triptych::Error, "Transcriber returned empty text" if text.blank?

      has_canonical = work && Lyrics::Document.canonical_for(work).present?
      kind = has_canonical ? "draft" : "canonical"
      doc = Lyrics::Document.create!(
        owner_id: work&.id&.to_s,
        frmt: kind == "canonical" ? "draft" : kind,
        name: title.presence || (work ? "#{work.title} (Transcribed)" : "Transcribed Lyric"),
        bpm: stem.respond_to?(:take) ? stem.take&.bpm : nil
      )
      doc.parse_content!(text)
      doc.promote_to_canonical! if kind == "canonical"
      doc.hydrate_tree!
    end

    # `Lyrics::Document` + `Prompts` (`music_palette`) -> Darkroom `music_generator`
    def compose_music_from_lyrics!(document, controls: {}, model_slug: nil)
      document.hydrate_tree!
      compiled = Prompts.builder
                        .prompt("Generate music matching these lyrics and themes ({{themes}}):\n\n{{lyrics}}")
                        .slots(themes: Array(document.theme_tags).join(", "), lyrics: document.to_markdown)
                        .with_controls(controls)
                        .build

      Adapters::MediaGen.execute_tool(
        tool_slug: "music_generator",
        input: { "prompt" => compiled, "bpm" => document.bpm || 120 },
        model_slug: model_slug,
        caller_ref: { "engine" => "triptych", "pipeline" => "lyrics_to_music", "document_id" => document.id }
      )
    end

    # Tarot Deck `Prompts` (`visual_deck`) -> Darkroom `Batch`
    def generate_tarot_deck_batch!(deck_name:, card_specs:, controls: {}, tool_slug: "image_generator", model_slug: nil)
      items = Array(card_specs).map do |spec|
        s = spec.transform_keys(&:to_s)
        prompt = Prompts.builder
                        .prompt("Tarot card '{{card_name}}' ({{arcana}}): {{imagery}}")
                        .slots(card_name: s["name"], arcana: s["arcana"] || "Major", imagery: s["imagery"] || s["prompt"])
                        .with_controls(controls)
                        .build
        { "label" => s["name"], "params" => { "prompt" => prompt } }
      end

      Adapters::MediaGen.create_batch(
        name: deck_name.to_s,
        tool_slug: tool_slug,
        items: items,
        model_slug: model_slug,
        caller_ref: { "engine" => "triptych", "pipeline" => "tarot_deck", "deck" => deck_name.to_s }
      )
    end

    # `Work` / `Album` / `Cut` -> Cover Art via Darkroom
    def generate_cover_art!(subject, prompt_override: nil, controls: {}, tool_slug: "image_generator", model_slug: nil)
      title = subject.respond_to?(:title) ? subject.title : subject.to_s
      tags = subject.respond_to?(:tags) ? Array(subject.tags).join(", ") : ""
      prompt = prompt_override.presence || Prompts.builder
                                                  .prompt("Album cover art for '{{title}}'. Visual motifs: {{tags}}")
                                                  .slots(title: title, tags: tags.presence || "nocturne, cobalt horizon, amber light")
                                                  .with_controls(controls)
                                                  .build

      Adapters::MediaGen.execute_tool(
        tool_slug: tool_slug,
        input: { "prompt" => prompt },
        model_slug: model_slug,
        caller_ref: { "engine" => "triptych", "pipeline" => "cover_art", "title" => title }
      )
    end

    def extract_text(res)
      return res.to_s if res.is_a?(String)
      return "" unless res.is_a?(Hash)

      r = res[:result] || res["result"] || res
      return r.to_s if r.is_a?(String)

      (r[:text] || r["text"] || r[:transcript] || r["transcript"] || r[:output] || r["output"] || "").to_s
    end
  end
end
