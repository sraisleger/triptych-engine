---
type: tracker
name: triptych-agentic-production-tracker
title: Triptych Agentic Production — Implementation Tracker
description: Phase-by-phase tracker and Obj/Conx schema bridge ledger for AGENTIC_PRODUCTION_SPEC.md
date: 2026-11-21
version: triptych 0.1.0 · scythe 0.9.1 · darkroom 0.1.0 · vybz 0.1.0
status: active
tags: [triptych, tracker, narrative, lyrics, prompts, scythe, vybz, darkroom]
related: [AGENTIC_PRODUCTION_SPEC.md, ARCHITECTURE.md, ../WORK.md]
---

# Triptych Agentic Production — Tracker

**Spec:** [`AGENTIC_PRODUCTION_SPEC.md`](AGENTIC_PRODUCTION_SPEC.md) · **Live VAMP DB:** `storage/db/primary/{development,test}.sqlite3`

> **Design Rule — LLM Model Transparency & Dev-Free Default (2026-11-22):**
> 1. In `development`/`test` (unless `ALLOW_PAID_LLM=1` or an explicit model string is selected), `Triptych::LLM.resolve_model` defaults all symbol presets (`:assistant`, `:lyrics`, etc.) to `nvidia/nemotron-3.5-super-vl:free` (`config/savvy_openrouter.yml`).
> 2. Every UI surface that triggers an LLM call must expose the active model visibly (via a model select dropdown when selectable, or a badge/tooltip/status readout) so accidental paid-tier calls are never silent. Shared `Panel::OpenrouterModelSelect` component tracked in Phase 5 (`TAP-050`).

## Schema Bridge Ledger (Zero Migrations in VAMP)

All new persistence bridges onto existing tables in `storage/db/primary`; dedicated schema changes are tracked in root `PUNCHLIST.md` for post-build / standalone extraction.

| Domain Model | Base Class / Table | Key Column Mapping (`objs` / `conxs` / `triptych_*`) |
|---|---|---|
| `Obj` / `Conx` | `objs` / `conxs` (VAMP `app/models/`) | UUID string `id`, STI `type`, `data` (`{}`), `settings` (`{}`), standalone fallback in `Triptych::ObjRecord` / `Triptych::ConxRecord` |
| `Triptych::Prompts::Template` | `< Obj` (`objs`) | `name`: slug/title · `frmt`: domain · `content`: template body (`{{slot}}`) · `data`: `{ active_controls, slots, target_tool }` |
| `Triptych::Prompts::Preset` | `< Obj` (`objs`) | `name`: slug/title · `frmt`: domain · `parent_id`: template_id · `description` · `data`: `{ control_values, slot_values, tags }` |
| `Triptych::Prompts::SkillExample` | `< Obj` (`objs`) | `name`: control_name · `frmt`: domain · `content`: rendered prompt · `summary`: output excerpt · `data`: `{ value, control_values, asset_ref }` |
| `Triptych::Lyrics::Document` | `< Obj` (`objs`) | `owner_id`: `work_id.to_s` · `alt_id`: base canonical `doc.id` · `frmt`: **`canonical\|alt\|ext\|draft`** · `status`: `draft\|revising\|locked` · `name`: title · `content`: full text · `summary`: variant notes · `data`: `{ variant_kind, take_id, theme_tags, bpm, key, meter, counts }` · `settings`: `{ stance_metadata, active_controls }` |
| `Triptych::Lyrics::Section` | `< Obj` (`objs`) | `parent_id`: `doc.id` · `group_id`: `doc.id` · `seq`: index · `frmt`: `verse\|chorus\|bridge\|intro\|outro\|pre_chorus\|hook` · `name`: label · `loc_id`: `triptych_section_id` · `content`: section text · `data`: `{ section_hash, bar_count, is_extended_addition }` |
| `Triptych::Lyrics::Line` | `< Obj` (`objs`) | `parent_id`: `section.id` · `group_id`: `doc.id` · `seq`: index · `content`: line text · `data`: `{ line_hash, syllable_count, stress_pattern, rhyme_key, bar_span }` |
| `Triptych::Lyrics::Word` | `< Obj` (`objs`) | `parent_id`: `line.id` · `group_id`: `doc.id` · `seq`: index · `name`: surface token · `content`: normalized stem · `data`: `{ char_start, char_end, syllables, stress, rhyme_tail, gender_role, locked }` |
| `Triptych::Lyrics::Link` | `< Conx` (`conxs`) | `parent_id`: `doc.id` · `src_id`: word/line id · `dst_id`: word/line id · `name`: `end_rhyme\|internal_rhyme\|motif\|entity_ref\|gender_alignment\|callback\|alliteration` · `data`: `{ label, confidence, note }` |
| `Triptych::Work` theme sync | `triptych_works` (existing) | Canonical `Lyrics::Document#theme_tags` writes through to existing `triptych_works.tags` JSON array |

---

## Phase 0 — Schema Bridge, Extraction Seams, `Triptych::LLM` & `Triptych::Narrative` Merge

- [x] **TAP-001** (S) Add `Obj` (`app/models/obj.rb`) and `Conx` (`app/models/conx.rb`) base models in VAMP + `Triptych::SchemaBridge` supporting both VAMP's `storage/db/primary` SQLite and standalone unit tests — done 2026-11-21
- [x] **TAP-002** (S) Fix `vendor/vybz` boot & `Coltrane` 2.1.5 drift: lazy-load `Mgmt` (`Vybz.attach_mgmt!`), guard `RubyLLM` key config, and port `songwriter_toolset.rb` to Coltrane 2.1.5 (`220/220` vybz specs green in 4.26s offline) — done 2026-11-21
- [x] **TAP-003** (S) Fix `Backbeat` Zeitwerk extra-file warning in `engines/triptych-engine` loader setup — done 2026-11-21
- [x] **TAP-004** (M) Create extraction-ready `Triptych::Adapters::{Daw, MediaGen, Rag, Publishing}` facades — done 2026-11-21
- [x] **TAP-005** (M) Promote `LLMKit` → `Triptych::LLM` (`lib/triptych/llm.rb`) with `SavvyOpenrouter` chat + `tools:` / `tool_calls` support + injectable test client; keep `LLMKit` / `LLMKit::Configurable` aliases — done 2026-11-21
- [x] **TAP-006** (L) Consolidate `WritersRoom` into `Triptych::Narrative`: expose `Triptych::Narrative` namespace + transitional `WritersRoom` / `WR` aliases, fold routes into `Triptych::Engine` under `/trip/narrative`, make `Account` optional on models, repair `TimewaveData`/`WaveformData` divination seam, and verify all WR/Triptych test suites — done 2026-11-21

---

## Phase 1 — Prompt Composition Studio & Hierarchical Lyric Workspace (`Triptych::Prompts` + `Triptych::Lyrics`)

- [x] **TAP-010** (M) Implement `Triptych::Prompts` core (`Control`, `ControlRegistry`, `PromptBuilder` with `:dial`/`:bipolar`/`:categorical` scales + `{{slot}}` template interpolation, `Preset`, `SkillMemory`) — done 2026-11-21
- [x] **TAP-011** (S) Author domain YAML control packs under `config/prompt_controls/` (`lyrics.yml`, `music_palette.yml`, `visual_deck.yml`, `producer.yml`) + default presets — done 2026-11-21
- [x] **TAP-012** (S) Implement `Obj`-backed `Triptych::Prompts::{Template, Preset, SkillExample}` persistence + seed/export helpers — done 2026-11-21
- [x] **TAP-013** (M) Build `/trip/prompts` controller + Night Cyclorama Phlex Prompt Studio view + reusable `Panel::PromptDrawer` + `triptych--prompt-studio` Stimulus controller — done 2026-11-21
- [x] **TAP-014** (M) Implement `Triptych::Lyrics` `Obj`/`Conx` models (`Document`, `Section`, `Line`, `Word`, `Link`) with 2-query `group_id` tree hydration, `canonical` / `alt` / `ext` / `draft` Work version lifecycle (`promote_to_canonical!`), and `Triptych::Work#tags` sync — done 2026-11-21
- [x] **TAP-015** (M) Implement zero-LLM deterministic `Triptych::Lyrics::DocumentParser` & `Prosody` helper (section header splitting, line/word tokenization, vowel-cluster syllable estimator, phonetic rhyme-tail key, pronoun/`gender_role` lexical tagger, deterministic rhyme/motif link seed, `SHA256` `line_hash` / `section_hash`) — done 2026-11-21
- [x] **TAP-016** (M) Implement batched `Triptych::Lyrics::AnalysisService` (`analyze_document` dirty-section single-call JSON pass, `suggest_revisions` blank-fill/meter batch, `derive_alt_version!` holistic meter/rhyme-safe gender-alignment & POV generator + deterministic offline fallback, `derive_ext_version!` extended-section composer) — done 2026-11-22
- [x] **TAP-017** (L) Build `/trip/lyrics` & `/trip/works/:work_id/lyrics` controller + Night Cyclorama Phlex Workspace (Work version switcher `CANONICAL` / `ALT` / `EXT` / `DRAFTS`, Writing Mode ↔ Revision Mode word/link inspector, Cascade Impact panel, embedded Prompt Controls drawer) + `triptych--lyric-studio` Stimulus controller — done 2026-11-22
- [x] **TAP-018** (M) Comprehensive unit + VAMP `storage/db/primary` integration test pass for Phase 0 + Phase 1 — done 2026-11-22

### TAP-018 Verification Results (2026-11-22)

- Standalone unit suites: all green — `prompts_and_lyrics` (5 runs/72 assertions), `phase0_foundation`, `triptych_unit`, `writers_room`, `directable`, `dramatica_engine`, `scene_director`, `spec_analyzer`, `story_architect`, `song_readings_parser`, `subtext_*`, `transcript_exporter`, `character_narrative_representation`.
- Live HTTP+DB smoke (`.windsurf/scripts/trip_phase1_smoke.rb`, `RAILS_ENV=test` → `storage/db/primary/test.sqlite3`, deterministic `Triptych::LLM.test_client`): **12/12 PASS** — `GET /trip/prompts`, `GET /trip/prompts.json`, `POST /trip/prompts/compile.json`, `GET /trip/works/:id/lyrics`, `POST /trip/lyrics.json`, `GET /trip/lyrics/:id`, `fork_alt`, `fork_ext` (4 sections), `analyze` (1 LLM call + theme_tags), `revise`, `promote`, Obj/Conx persistence.
- Pre-existing gap (not a Phase 1 regression): `test/triptych/v1_feature_test.rb` errors standalone (23) — requires a live AR connection the engine test env never provided; unchanged since initial commit. Punchlisted.

### TAP-018 Fixes Found During Verification

- `lyrics_studio.rb`: Phlex 2.x rejects inline `onchange` (`Unsafe attribute name`) — moved work-picker nav to `triptych--lyric-studio#navigate` Stimulus action.
- `Triptych::LLM` mixin: `include ::LLMKit` did not propagate `primary_llm`/`fallback_llm` DSL — root cause is two `LLMKit` implementations: the bundled `llm_kit` **gem** (`~/projects/2026/LIBS/LLM_KIT`, DSL lives in `LLMKit::Configurable`) and the vendored `lib/writers_room/llm_kit.rb` (which no-ops via `return if defined?(LLMKit)` when the gem is present). Fixed via `base.include(::LLMKit::Configurable)` in `LLM.included` — resolves to the gem mixin or the vendored concern (aliased at `llm.rb:7`) in either configuration.
- `Triptych::LLM.resolve_model` referenced vendored-only `LLMKit::{PresetResolver,ModelResolver}` — added `llmkit_resolve` supporting the gem's `LLMKit::Resolver` (`config/openrouter_presets.yml` + `.cache/openrouter_models.yml`, file-only, no network) with vendored fallback.
- Earlier in the phase: `protect_from_forgery :null_session` → JSON-only `skip_forgery_protection` (session-hash wipe), `Obj.connected?` lazy-connect guards → `data_source_exists?`, `WritersRoom` `Account` optional + `active_controls` hash/registry contract fix in Prompts, `Prosody` rhyme-classification fix.

---

## Phase 2 — Ear-Tuned Presets & Side-by-Side Production Console (`Triptych::Production`)

- [x] **TAP-020** (M) `Vybz::Preset` (`vendor/vybz/lib/vybz/preset.rb` — `:single_fx`, `:fx_chain`, `:track_template` — batched normalized param vector + sanitized `<FXCHAIN>`/`<TRACK>` chunk capture/apply; 5/5 specs green) + `Triptych::Production::StudioPreset < Obj` + YAML sync (`data/presets/`) — done 2026-11-22
- [x] **TAP-021** (S) Scythe `InsertMediaOnTrack` cursor- and selection-preserving Lua composite (`engines/scythe/reaper/scythe_bridge/composites.lua`) + embedded Lua spec (`9/9` green) + `Vybz::DAW::ReaperBridge#insert_audio` upgrade (`18/18` green) — done 2026-11-22
- [x] **TAP-022** (M) `Production::Session` & `Production::Turn` (`< Obj`) + `ProjectDiffer` live REAPER human-edit detector + `TurnRunner` (`Undo_BeginBlock`/`EndBlock`, tool loop with `Production::Tools` + Scythe, `ProductionTurnJob` on `:reaper_bridge`, `Triptych::ProductionChannel` + polling fallback) — done 2026-11-22
- [x] **TAP-023** (M) `Production::ProjectScaffolder` (`Take` BPM/time-sig/sections/stems → REAPER markers + tracks + `InsertMediaOnTrack`), `MidiSectionWriter` (section-aware MIDI generation + `midi_capture_pattern`), and `Coltrane` 2.1.5 flat API fix in `vendor/vybz/lib/vybz/ai/tools/songwriter_toolset.rb` — done 2026-11-22
- [x] **TAP-024** (L) Night Cyclorama `/trip/production` split-pane Co-Pilot UI (`Triptych::Views::ProductionStudio` + `triptych--production` Stimulus controller + `Triptych::ProductionController` + `/trip/production*` routes) — Impeccable `detect.mjs` clean (`[]`), `production_phase2_test.rb` `4/4` (36 assertions), live HTTP+DB smoke `8/8` PASS (`.windsurf/scripts/trip_phase2_smoke.rb`) — done 2026-11-22

---

## Phase 3 — Workflow Capture & Batch Song-Library Replay (`Vybz::Recipe`)

- [x] **TAP-030** (M) `Vybz::Recipe` (`vendor/vybz/lib/vybz/recipe.rb` — YAML-serializable declarative pipeline; 2/2 specs green) + `Triptych::Production::RecipeRunner` (`project_init`, `import_stems`, `gain_stage_lufs`, `apply_preset`, `create_bus_send`, `save_rpp`, `render_master` + AudioAnalysis QC) — done 2026-11-22
- [x] **TAP-031** (M) `Production::RecipeExtractor` (distills `Production::Session` → `Vybz::Recipe`) + `Production::Governance` (`Leashed` guardrails, `.RPP` `mtime` overwrite protection, `MAX_AGENT_DRIFT_DB = 3.0`, mandatory 1-song Canary Gate) — done 2026-11-22
- [x] **TAP-032** (M) `Production::{Workflow, WorkflowRun, WorkflowRunItem}` (`< Obj`) + `WorkflowBatchJob` (`:reaper_bridge`) + `/trip/production` Workflows & Batch Replay UI (`distill_workflow`, `canary`, `approve`, `batch`) — `production_phase3_test.rb` (16 assertions) + 10/10 HTTP+DB smoke PASS — done 2026-11-22

---

## Phase 4 — `Darkroom::PublicApi` & Cross-Engine Creative Pipelines

- [x] **TAP-040** (M) `Darkroom::PublicApi` (`engines/darkroom/lib/darkroom/public_api.rb`) + `/darkroom/api/v1/*` (`Darkroom::API::V1::{Tools,Pipelines,Batches,Predictions}Controller`) + `caller_ref` `Vent::EventBus` completion events + `Triptych::Adapters::MediaGen` dual-transport client (`:in_process` / `:http`) — live `GET /darkroom/api/v1/tools -> 200 (9 tools)` — done 2026-11-22
- [x] **TAP-041** (M) `Triptych::MediaPipelines` (`engines/triptych-engine/lib/triptych/media_pipelines.rb`) connecting Vocal Stem → `transcriber` → `Lyrics::Document`, `Lyrics` + `Prompts` → `music_generator`, Tarot `Batch` (`visual_deck`), and `Work`/`Album` cover art pipeline (`media_pipelines_phase4_test.rb` 2/2, 9 assertions) — done 2026-11-22

---

## Phase 5 — Pare-Down, Schema Promotion & Standalone Extraction Spec

- [ ] **TAP-050** (M) Retire legacy `Vybz::AI::Orchestrator` regex stubs, freeze `Studio::Engine`, review schema punchlist promotions, and author standalone `triptych` Rails-app extraction spec
