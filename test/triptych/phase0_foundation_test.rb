# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "date"
require "triptych"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class SampleBridgeObj < Obj
  data_attr :syllable_count, default: 0
  data_attr :tags, default: []
  settings_attr :mode, default: "draft"
end

class SampleBridgeConx < Conx
  data_attr :confidence, default: 1.0
end

class Phase0FoundationTest < Minitest::Test
  def setup
    Obj.delete_all
    Conx.delete_all
    Triptych::LLM.test_client = nil
    Triptych::Adapters::Rag.custom_retriever = nil
  end

  def test_obj_and_conx_schema_bridge_roundtrip
    node_a = SampleBridgeObj.create!(name: "Line 1", content: "hello dark harbor", syllable_count: 5, tags: ["sea"], mode: "revision")
    node_b = SampleBridgeObj.create!(name: "Line 2", content: "beneath the harbor", syllable_count: 5)

    assert_match(/\A[0-9a-f-]{36}\z/, node_a.id)
    assert_equal "SampleBridgeObj", node_a.type
    assert_equal 5, node_a.reload.syllable_count
    assert_equal ["sea"], node_a.tags
    assert_equal "revision", node_a.mode

    edge = SampleBridgeConx.create!(parent_id: node_a.id, src_id: node_a.id, dst_id: node_b.id, name: "end_rhyme", confidence: 0.92)
    assert_match(/\A[0-9a-f-]{36}\z/, edge.id)
    assert_in_delta 0.92, edge.reload.confidence, 0.001

    node_b.soft_delete!
    assert_equal [node_a.id], SampleBridgeObj.active.pluck(:id)
  end

  def test_triptych_llm_model_resolution_json_and_tool_calls
    assert_equal "nvidia/nemotron-3.5-super-vl:free", Triptych::LLM.resolve_model(:lyrics)

    calls = []
    fake_client = lambda do |messages:, model:, **opts|
      calls << { messages: messages.dup, model: model, opts: opts }
      if calls.size == 1 && opts[:tools]
        {
          "choices" => [{
            "message" => {
              "role" => "assistant",
              "content" => nil,
              "tool_calls" => [{
                "id" => "call_1",
                "function" => { "name" => "dsl_set_tempo", "arguments" => '{"bpm":124}' }
              }]
            }
          }]
        }
      else
        {
          "choices" => [{
            "message" => {
              "role" => "assistant",
              "content" => "```json\n{\"ok\":true,\"bpm\":124}\n```"
            }
          }]
        }
      end
    end

    session = Triptych::LLM.chat(preset: :assistant, client: fake_client)
    first = session.ask("Set tempo to 124", system: "Be helpful", tools: [{ type: "function", function: { name: "dsl_set_tempo" } }])
    assert_equal 1, first.tool_calls.size
    assert_equal "dsl_set_tempo", first.tool_calls.first[:name]
    assert_equal({ "bpm" => 124 }, first.tool_calls.first[:arguments])

    session.push(first.raw_message)
    session.push({ role: "tool", tool_call_id: "call_1", content: "Tempo set to 124 BPM" })
    second = session.continue
    assert_equal({ "ok" => true, "bpm" => 124 }, second.json)
  end

  def test_triptych_narrative_consolidation_and_divination_seam
    assert_same ::WritersRoom, Triptych::Narrative
    engine = Triptych::Narrative::Engines::Tarot::SpreadEngine.new
    spread = engine.generate_spread("The Fool")
    assert spread[:spread]
    assert spread[:phase_mapping]

    # Verify repaired TimewaveData / WaveformData seam
    novelty = Triptych::Narrative::Engines::Divination::HexagramMapping.novelty_hexagram_for_date(Date.new(2026, 11, 21))
    assert novelty[:hexagram_name]

    clock = Triptych::Narrative::Engines::Divination::CosmologicalClock.new(start_date: Date.new(2026, 11, 21))
    mod = clock.moderate_cycle
    assert mod.key?(:timewave_novelty)
  end

  def test_rag_adapter_graceful_fallback_and_injection
    assert_equal "", Triptych::Adapters::Rag.retrieve_context("chorus hook", db_name: :song_analyses)
    Triptych::Adapters::Rag.custom_retriever = ->(q, db_name:, top_k:) { "[#{db_name}] #{q} (#{top_k})" }
    assert_equal "[lyrics] chorus hook (3)", Triptych::Adapters::Rag.retrieve_context("chorus hook", db_name: :lyrics, top_k: 3)
  end
end
