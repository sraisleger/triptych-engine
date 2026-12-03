# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"
require "ostruct"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class MediaPipelinesPhase4Test < Minitest::Test
  def setup
    Obj.delete_all
    Conx.delete_all
    @calls = []
    calls = @calls
    backend = Object.new
    backend.define_singleton_method(:execute_tool) do |tool_slug:, input:, model_slug: nil, caller_ref: {}|
      calls << [:execute_tool, tool_slug, input, caller_ref]
      case tool_slug
      when "transcriber"
        { ok: true, result: { "text" => "[Verse 1]\nNeon rain on empty rails\n\n[Chorus]\nHold the signal through the night" } }
      else
        { ok: true, result: { "url" => "https://example.local/out.png" } }
      end
    end
    backend.define_singleton_method(:create_and_run_batch) do |name:, tool_slug:, items:, model_slug: nil, caller_ref: {}|
      calls << [:batch, name, tool_slug, items.size, caller_ref]
      { ok: true, batch_id: 77, status: "running", launched_count: items.size }
    end
    Triptych::Adapters::MediaGen.backend = backend
  end

  def teardown
    Triptych::Adapters::MediaGen.backend = nil
  end

  def test_transcribe_stem_to_lyrics_creates_canonical_document
    stem = OpenStruct.new(file_path: "/tmp/vox.wav")
    doc = Triptych::MediaPipelines.transcribe_stem_to_lyrics!(stem, title: "Transcribed Track")
    assert_equal 2, doc.section_count
    assert_equal 2, doc.line_count
    assert_equal :execute_tool, @calls.first[0]
    assert_equal "transcriber", @calls.first[1]
  end

  def test_compose_music_and_tarot_batch_and_cover_art
    doc = Triptych::Lyrics::Document.create!(frmt: "canonical", name: "Static", theme_tags: %w[nocturne static])
    doc.parse_content!("[Chorus]\nStatic on the wire")

    res_music = Triptych::MediaPipelines.compose_music_from_lyrics!(doc, controls: { "MoodValence" => 3 })
    assert res_music[:ok]
    assert_equal "music_generator", @calls.last[1]

    res_batch = Triptych::MediaPipelines.generate_tarot_deck_batch!(
      deck_name: "Night Cyclorama Deck",
      card_specs: [{ name: "The Tower", imagery: "Cobalt lightning" }, { name: "The Moon", imagery: "Amber tide" }]
    )
    assert res_batch[:ok]
    assert_equal 2, res_batch[:launched_count]

    res_cover = Triptych::MediaPipelines.generate_cover_art!(OpenStruct.new(title: "Night Static", tags: %w[cobalt amber]))
    assert res_cover[:ok]
  end
end
