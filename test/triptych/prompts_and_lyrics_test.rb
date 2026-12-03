# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)
$LOAD_PATH.unshift File.expand_path("../../app/models", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"

Triptych::SchemaBridge.boot_in_memory_sqlite!

unless defined?(Triptych::Work)
  module Triptych
    class Work < ActiveRecord::Base
      self.table_name = "triptych_works"
    end
  end
end

class PromptsAndLyricsTest < Minitest::Test
  SAMPLE_LYRIC = <<~LYRIC
    [Verse 1]
    She waited by the harbor light
    Watching the silver water shine
    Her shadow trembled in the night
    Beneath the harbor sign

    [Chorus]
    Carry her voice across the bay
    Hold the ember till the dawn
  LYRIC

  def setup
    Obj.delete_all
    Conx.delete_all
    Triptych::Work.delete_all
    Triptych::LLM.test_client = nil
    Triptych::Prompts.reload_registry!
  end

  def test_prompt_registry_packs_slots_presets_and_skill_memory
    reg = Triptych::Prompts.registry
    assert_includes reg.domains, "lyrics"
    assert_includes reg.domains, "music_gen"
    assert_includes reg.domains, "visual_art"
    assert_includes reg.domains, "daw_producer"

    Triptych::Prompts.seed_defaults!
    tpl = Triptych::Prompts::Template.active.find_by!(name: "lyric-section-composer")
    preset = Triptych::Prompts::Preset.active.find_by!(name: "Nocturne Intimate Lyricist")

    reg.skill_memory.record("MetaphorDensity", 7, "Write verse", "Rust ate the timetable while winter arrived", domain: "lyrics")

    compiled = Triptych::Prompts.builder(reg)
                                .template(tpl)
                                .slots(title: "Harbor Signal", key_and_tempo: "F#m · 118 BPM", theme: "missed ferry", sections: "Verse 1, Chorus")
                                .with_preset(preset)
                                .with_skill_memory("MetaphorDensity")
                                .build

    assert_includes compiled, "Write song lyrics for 'Harbor Signal' in F#m · 118 BPM."
    assert_includes compiled, "CONTROL ACTIVATION: MetaphorDensity = 7"
    assert_includes compiled, "LEARNED KEEPER EXAMPLES FOR MetaphorDensity:"
    assert_equal 1, Triptych::Prompts::SkillExample.active.count
  end

  def test_lyric_document_hierarchy_prosody_links_and_two_query_hydration
    work = Triptych::Work.create!(slug: "harbor-signal", title: "Harbor Signal", tags: ["indie"])

    doc = Triptych::Lyrics::Document.create!(
      work_id: work.id,
      version_kind: "draft",
      title: "Harbor Signal"
    )
    doc.parse_content!(SAMPLE_LYRIC)

    assert_equal 2, doc.section_count
    assert_equal 6, doc.line_count
    assert_operator doc.word_count, :>=, 30

    # Verify hierarchy: Document -> Section -> Line -> Word
    verse = doc.sections.first
    chorus = doc.sections.last
    assert_equal "verse", verse.section_kind
    assert_equal "Verse 1", verse.label
    assert_equal 4, verse.lines.size
    assert_equal "chorus", chorus.section_kind

    first_line = verse.lines.first
    assert_operator first_line.syllable_count, :>=, 7
    assert_equal "A", verse.lines[0].rhyme_key
    assert_equal "A", verse.lines[2].rhyme_key # light / night
    assert_equal "B", verse.lines[1].rhyme_key
    assert_equal "B", verse.lines[3].rhyme_key # shine / sign

    # Verify gender tagging on Words ("She", "Her", "her")
    gendered_stems = doc.gendered_words.map(&:stem)
    assert_includes gendered_stems, "she"
    assert_includes gendered_stems, "her"

    # Verify deterministic Link creation (end_rhyme light<->night & shine<->sign, motif harbor<->harbor)
    link_kinds = doc.links.map(&:kind)
    assert_includes link_kinds, "end_rhyme"
    assert_includes link_kinds, "motif"

    # Verify fresh reload hydrates entire tree in <= 2 queries (objs + conxs)
    fresh = Triptych::Lyrics::Document.find(doc.id)
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      queries << payload[:sql] unless payload[:name] == "SCHEMA"
    end
    fresh.hydrate_tree!
    ActiveSupport::Notifications.unsubscribe(subscriber)

    assert_equal 2, queries.size
    assert_equal 6, fresh.all_lines.size
  end

  def test_canonical_alt_ext_draft_work_versioning_and_work_tag_sync
    work = Triptych::Work.create!(slug: "night-ferry", title: "Night Ferry", tags: ["ballad"])

    d1 = Triptych::Lyrics::Document.create!(work_id: work.id, title: "Night Ferry v1", theme_tags: ["harbor", "fog"])
    d1.parse_content!(SAMPLE_LYRIC)
    d1.promote_to_canonical!

    assert d1.reload.canonical?
    assert_equal %w[ballad harbor fog], work.reload.tags

    # Promoting a second draft demotes d1 back to draft — never two canonicals
    d2 = Triptych::Lyrics::Document.create!(work_id: work.id, title: "Night Ferry v2", theme_tags: ["winter"])
    d2.parse_content!(SAMPLE_LYRIC)
    d2.promote_to_canonical!

    assert d2.reload.canonical?
    assert d1.reload.draft?
    assert_equal d2.id, Triptych::Lyrics::Document.canonical_for(work).id
    assert_includes work.reload.tags, "winter"
  end

  def test_batched_analysis_service_single_call_and_hash_cache
    work = Triptych::Work.create!(slug: "mercury-tide", title: "Mercury Tide", tags: [])
    doc = Triptych::Lyrics::Document.create!(work_id: work.id, title: "Mercury Tide")
    doc.parse_content!(SAMPLE_LYRIC)
    doc.promote_to_canonical!

    llm_invocations = 0
    fake_client = lambda do |messages:, model:, **|
      llm_invocations += 1
      {
        "choices" => [{
          "message" => {
            "role" => "assistant",
            "content" => {
              "lines" => [
                { "section_seq" => 0, "line_seq" => 0, "stress_pattern" => "x / x / x / x /", "rhyme_key" => "A" }
              ],
              "links" => [
                { "kind" => "internal_rhyme", "src_stem" => "silver", "dst_stem" => "trembled", "note" => "liquid consonant echo" }
              ],
              "theme_tags" => %w[maritime nocturne longing]
            }.to_json
          }
        }]
      }
    end

    svc = Triptych::Lyrics::AnalysisService.new(client: fake_client)
    res1 = svc.analyze_document!(doc)
    assert_equal false, res1[:cached]
    assert_equal 1, llm_invocations
    assert_equal "x / x / x / x /", doc.sections.first.lines.first.stress_pattern
    assert_includes doc.links.map(&:kind), "internal_rhyme"
    assert_includes work.reload.tags, "maritime"

    # Second call with unchanged lyrics hits line/doc hash cache — 0 LLM calls!
    res2 = svc.analyze_document!(doc)
    assert_equal true, res2[:cached]
    assert_equal 1, llm_invocations
  end

  def test_derive_alt_gender_alignment_and_ext_versions
    work = Triptych::Work.create!(slug: "twin-stars", title: "Twin Stars", tags: [])
    canonical = Triptych::Lyrics::Document.create!(work_id: work.id, title: "Twin Stars")
    canonical.parse_content!(SAMPLE_LYRIC)
    canonical.promote_to_canonical!

    # 1. Offline deterministic gender-alignment alt (fem -> masc)
    svc_offline = Triptych::Lyrics::AnalysisService.new
    alt_doc = svc_offline.derive_alt_version!(canonical, alignment: "fem_to_masc")

    assert alt_doc.alt?
    assert_equal canonical.id, alt_doc.source_document_id
    assert_includes alt_doc.to_markdown, "He waited by the harbor light"
    assert_includes alt_doc.to_markdown, "Carry him voice" # offline token swap; LLM mode rewrites grammar/rhymes holistically
    assert_includes alt_doc.links.map(&:kind), "gender_alignment"

    # 2. Holistic LLM-backed alt + ext generation (1 call each, never per-word)
    calls = 0
    fake_llm = lambda do |messages:, **|
      calls += 1
      user_text = messages.last[:content] || messages.last["content"]
      if user_text.include?("Target alignment")
        {
          "choices" => [{
            "message" => {
              "role" => "assistant",
              "content" => {
                "lyrics_markdown" => "[Verse 1]\nHe waited by the harbor light\nWatching the silver water shine\nHis shadow trembled in the night\nBeneath the harbor sign\n\n[Chorus]\nCarry his voice across the bay\nHold the ember till the dawn",
                "summary" => "Shifted she/her -> he/his while preserving natural possessive phrasing and AABB/ABAB meter",
                "aligned_pairs" => [{ "original" => "her voice", "replacement" => "his voice", "reason" => "possessive determiner" }]
              }.to_json
            }
          }]
        }
      else
        {
          "choices" => [{
            "message" => {
              "role" => "assistant",
              "content" => {
                "lyrics_markdown" => "#{canonical.to_markdown}\n\n[Bridge (Extended)]\nLanterns Swing on iron chains\nCalling back the distant tide\n\n[Outro Coda]\nHold the ember till the dawn",
                "added_sections" => ["Bridge (Extended)", "Outro Coda"],
                "summary" => "Added Bridge and Outro Coda matching 7-8 syllable meter"
              }.to_json
            }
          }]
        }
      end
    end

    svc_llm = Triptych::Lyrics::AnalysisService.new(client: fake_llm)
    smart_alt = svc_llm.derive_alt_version!(canonical, alignment: "fem_to_masc")
    ext_doc = svc_llm.derive_ext_version!(canonical, extra_sections: ["Bridge (Extended)", "Outro Coda"])

    assert_equal 2, calls # Exactly 1 call for alt + 1 call for ext!
    assert_includes smart_alt.to_markdown, "Carry his voice across the bay"
    assert ext_doc.ext?
    assert_equal 4, ext_doc.section_count
    assert ext_doc.sections.last.is_extended_addition

    # Work ordering returns canonical -> alt -> ext -> draft
    versions = Triptych::Lyrics::Document.for_work(work)
    assert_equal "canonical", versions.first.version_kind
    assert_includes versions.map(&:version_kind), "alt"
    assert_includes versions.map(&:version_kind), "ext"
  end
end
