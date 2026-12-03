---
type: spec
name: triptych-agentic-production-spec
title: Triptych — Unified Narrative, Lyric, Prompt & Agentic Production Specification
description: Comprehensive integration architecture folding WritersRoom, Lyric Writing, Prompt Composition, Scythe/Vybz Side-by-Side REAPER Production, Preset/Workflow Replay, and Darkroom Media Pipelines into Triptych with standalone-app extraction seams
date: 2026-11-21
version: triptych 0.1.0 · scythe 0.9.1 · darkroom 0.1.0 · vybz 0.1.0
status: approved
tags: [triptych, specification, architecture, narrative, lyrics, prompts, scythe, vybz, darkroom, reaper, extraction]
related: [AGENTIC_PRODUCTION_TRACKER.md, ARCHITECTURE.md, ../WORK.md, ../MED_TRACKER.md, dev/PRJ_REVIEW_FRACTAL_ALMANAC_LYRIC_STUDIO.md]
---

# Triptych — Unified Narrative, Lyric, Prompt & Agentic Production Specification

**Date:** 2026-11-21 · **Versions:** `triptych 0.1.0` · `scythe 0.9.1` · `darkroom 0.1.0` · `vybz 0.1.0`

## Table of Contents

- [0. Strategic Context & Standalone-Ready Posture](#0-strategic-context--standalone-ready-posture)
- [1. System Topology & Subsystem Roles](#1-system-topology--subsystem-roles)
- [2. Reintegrating `WritersRoom` as `Triptych::Narrative`](#2-reintegrating-writersroom-as-triptychnarrative)
- [3. Lyric Writing Workspace (`Triptych::Lyrics`)](#3-lyric-writing-workspace-triptychlyrics)
- [4. Prompt Composition Studio (`Triptych::Prompts`)](#4-prompt-composition-studio-triptychprompts)
- [5. Agentic DAW Production, Ear-Tuned Presets & Library Replay (`Triptych::Production` + `Vybz`)](#5-agentic-daw-production-ear-tuned-presets--library-replay-triptychproduction--vybz)
  - [5.1 Side-by-Side Co-Pilot Sessions & Live REAPER Diffing](#51-side-by-side-co-pilot-sessions--live-reaper-diffing)
  - [5.2 Ear-Tuned Preset Capture & Deployment (`Vybz::Preset`)](#52-ear-tuned-preset-capture--deployment-vybzpreset)
  - [5.3 Assisted MIDI Generation & Section-Aware Composition](#53-assisted-midi-generation--section-aware-composition)
  - [5.4 Workflow Capture & Batch Replay Across the Song Library (`Vybz::Recipe`)](#54-workflow-capture--batch-replay-across-the-song-library-vybzrecipe)
- [6. Darkroom Integration: UI vs Engine API vs VAMP Host API](#6-darkroom-integration-ui-vs-engine-api-vs-vamp-host-api)
- [7. Overlap Audit & Pare-Down Plan](#7-overlap-audit--pare-down-plan)
- [8. Phased Implementation Plan](#8-phased-implementation-plan)
- [9. Open Decisions](#9-open-decisions)

---

## 0. Strategic Context & Standalone-Ready Posture

`triptych-engine` is currently mounted at `/trip` inside the VAMP Rails monolith, where it already packages compositional audio playback, `MED` catalog management, `Subtext`/`Backbeat` behavioral runtimes, `WritersRoom`, and `Blish` publishing. **Triptych is slated for future extraction into its own standalone Rails application** (to be executed under a separate conversion spec once feature development stabilizes).

That destination explains why Triptych feels weighty for an engine—it is an application incubating inside VAMP to take advantage of VAMP's existing gem ecosystem, credentials, background workers, and sibling engines during rapid build-out.

### Architectural Rules for This Spec

1. **Build on VAMP's live stack now, behind explicit adapter seams.** Use `SavvyOpenrouter`, `RagnarService`, `Vent::EventBus`, Solid Queue, Solid Cable, `Scythe`, `Darkroom`, `Vybz`, `PromptControls`, `Ops`, `Guise`, and `Leashed` freely—but route cross-engine calls through `Triptych::Adapters::*` (`Daw`, `MediaGen`, `Rag`, `Publishing`, `Identity`) rather than scattering host constants across models and views.
2. **Work with VAMP's schema in place (`storage/db/primary/development.sqlite3`) — zero migrations during feature build-out.**
   - All 19 `triptych_*` tables (`triptych_works`, `triptych_takes`, `triptych_sections`, `triptych_stems`, etc.) plus VAMP's generic `objs` (`id` UUID string, `type`, `parent_id`, `group_id`, `owner_id`, `loc_id`, `alt_id`, `name`, `frmt`, `status`, `seq`, `content`, `summary`, `description`, `data` JSON, `settings` JSON) and `conxs` (`id` UUID string, `type`, `parent_id`, `src_id`, `dst_id`, `name`, `seq`, `status`, `description`, `data` JSON, `settings` JSON) are **already live** in `storage/db/primary/{development,test}.sqlite3`.
   - New Triptych domain models (`Lyrics::*`, `Prompts::*`, `Production::*`, and bridged `Narrative::*` records—note `writers_room_*` tables are not yet migrated into `storage/db/primary`) inherit from clean `Obj < ApplicationRecord` and `Conx < ApplicationRecord` base classes in VAMP, encapsulating all column/JSON mappings behind clean Ruby model accessors so callers never touch raw `data`/`settings` keys.
   - Dedicated `triptych_lyric_*`, `triptych_prompt_*`, `triptych_production_*`, and `writers_room_*` schema migrations are deferred to `PUNCHLIST.md` and the future standalone conversion spec.
3. **Keep UI self-contained in Night Cyclorama Phlex views.** Continue Triptych's established pattern (`WORK.md` Appendix A): `Phlex::HTML` full-document views + Stimulus controllers pinned in Triptych's own importmap, zero dependency on `Studio::Layouts` or host ERB layouts.
4. **Freeze `Studio::Engine` investment.** Leave `/studio/assistant` untouched as a working P3 prototype; lift its proven tool-calling loop mechanics into Triptych and schedule `Studio` for separate reanalysis/retirement.

---

## 1. System Topology & Subsystem Roles

```mermaid
graph TD
    subgraph "Triptych Application Core (engines/triptych-engine → future standalone app)"
        CAT["Catalog & Playback<br/>Work · Take · Stem · Section · Seam · Album"]
        NAR["Triptych::Narrative (← WritersRoom)<br/>StorySpec · Project · Scene · Character · Divination · Tarot"]
        LYR["Triptych::Lyrics<br/>LyricEntry · LyricLine · LyricLink · Meter/Rhyme Analysis"]
        PRM["Triptych::Prompts<br/>PromptTemplate · PromptPreset · PromptControls · SkillMemory"]
        PRD["Triptych::Production<br/>ProductionSession · ProductionTurn · StudioPreset · Workflow · WorkflowRun"]
        SUB["Subtext + Backbeat Runtime<br/>Guise::Actor · MusicalClock · Dimensions · EventStore"]

        NAR --> LYR
        PRM --> LYR & PRD & NAR
        CAT <--> LYR & PRD
        SUB <--> NAR & CAT & PRD

        subgraph "Triptych::Adapters (Extraction Boundary)"
            AD_DAW["Adapters::Daw"]
            AD_GEN["Adapters::MediaGen"]
            AD_RAG["Adapters::Rag"]
        end

        PRD --> AD_DAW
        LYR & PRM & PRD & NAR --> AD_GEN
        LYR & PRD & NAR --> AD_RAG
    end

    subgraph "Domain & Governance Gems (move with Triptych on extraction)"
        VYBZ["Vybz (vendor/vybz)<br/>DAW::ReaperBridge · Preset · Recipe<br/>Techniques · AudioAnalysis · ReaperActions"]
        OPS["Ops + Leashed + PromptControls<br/>Ops::Pipe · Safety Gates · Control Dials"]
    end

    subgraph "Execution & Media Engines (in-process now → MCP / HTTP LAN services later)"
        SCY["Scythe 0.9.1 (engines/scythe)<br/>FileBridge v2 · 266 Tools · MidiGeneration<br/>AudioAnalysis Accessors · RenderJob"]
        DRK["Darkroom (engines/darkroom)<br/>PublicApi / REST v1 · Pipelines · Batches<br/>Replicate + OpenRouter (Music · Image · STT · TTS)"]
        RAG["RagnarService (VAMP host)<br/>:scythe_bridge · :tabs · :song_analyses · :lyrics"]
        RPR[("Live REAPER Process<br/>scythe_bridge.lua · .RPP · VST/JSFX")]
    end

    AD_DAW --> VYBZ & OPS --> SCY <--> RPR
    AD_GEN --> DRK
    AD_RAG --> RAG
```

### Role Assignment Across Existing Assets

| Asset | Assigned Role | Keep / Change |
|---|---|---|
| **`Triptych`** | Primary creative workbench, catalog authority (`Work`/`Take`/`Stem`/`Section`/`Album`), UI host, ActionCable streaming, and Solid Queue job orchestrator. | **Expand** with `Narrative`, `Lyrics`, `Prompts`, and `Production` slices. |
| **`WritersRoom`** | Narrative engine, character/listener memory, tarot/timewave divination, `LLMKit` model resolution. | **Fold into `Triptych::Narrative`** (honors Decision D2 in `WORK.md`) and mount routes under `/trip/narrative`. |
| **`Vybz`** (`vendor/vybz`) | Pure-Ruby DAW & music-production domain library (no Rails, no UI, no LLM chat loop). | **Keep as domain layer**: `DAW::ReaperBridge`, `ReaperActions`, `Techniques`, `AudioAnalysis`, plus new portable **`Vybz::Preset`** and **`Vybz::Recipe`** value/serializer objects. Retire regex `AI::Orchestrator`. |
| **`Scythe`** (`0.9.1`) | Low-level REAPER bridge, 266 ReaScript/DSL/MIDI/Audio tools, MCP server, async `RenderJob`. | **Use as-is.** Zero host/Vybz/Triptych constants enter `engines/scythe`. Add pure Lua composites only if profiling or UX requires (e.g., cursor-safe `InsertMediaAt`). |
| **`Darkroom`** | Multi-provider (Replicate + OpenRouter) generative media execution engine (image, reference-conditioned music, transcription, TTS) with `Pipeline` and `Batch` executors. | **Expose programmatic `Darkroom::PublicApi` + `/darkroom/api/v1/*`**; keep Darkroom's own UI strictly as model catalog / cost inspector / pipeline debugger. |
| **`PromptControls` + `LLMKit`** | Declarative prompt dials/anchors/presets/skill-memory + multi-tier model/fallback resolver. | **Promote to shared foundation** for `Lyrics`, `Prompts`, `Narrative`, and `Production`. Add tool-calling passthrough to `LLMKit`. |
| **`Guise` + `Ops` + `Leashed`** | Behavioral actors (`Subtext::Agent < Guise::Actor`) + CLI MCP client (`Guise`), deterministic step pipelines (`Ops::Pipe`), and batch/destructive safety gates (`Leashed`). | **Adopt selectively.** Do *not* introduce `Chi` or `BigRig`—Triptych already has `Subtext` + Solid Queue + `StreamingSceneDirector`. |

---

## 2. Reintegrating `WritersRoom` as `Triptych::Narrative`

Today `lib/triptych.rb` eagerly `require`s `writers_room`, and `Triptych::Divination::Dealer` calls `WritersRoom::Engines::Tarot::SpreadEngine` at runtime—yet `WritersRoom::Engine` draws its routes in `config/routes.rb`, which VAMP never mounts, leaving `SpecsController`, `ProjectsController`, `ScenesController`, and `StagesController` unreachable over HTTP.

### 2.1 Consolidation Mechanics

1. **Single Engine, Unified Routes:** Retire `WritersRoom::Engine` as a separate mountable engine and delete the unused `config/triptych_routes.rb` shadow file. Draw narrative routes inside `Triptych::Engine` under `namespace :narrative` (`/trip/narrative/specs`, `/trip/narrative/projects`, `/trip/narrative/stage`, `/trip/narrative/divination`).
2. **Namespace Move (`WORK.md` §3, Decision D2):** Move `lib/writers_room/**` → `lib/triptych/narrative/**` and `app/*/writers_room/**` → `app/*/triptych/narrative/**` as a single scripted commit before adding new features:
   - Keep existing database table names (`self.table_name = "writers_room_projects"`, etc.) so existing migrations and SQLite data require zero schema churn.
   - Make `belongs_to :account, optional: true` on `Project` and `Storyform` so standalone extraction works single-user without VAMP's `Account` model.
   - Maintain transitional `WritersRoom = Triptych::Narrative` and `WR = Triptych::Narrative` aliases until all tests and cable channels (`triptych:narrative:*`) pass.
3. **Quarantine `Dramatica`:** Keep `Triptych::Narrative::Engines::Dramatica` behind a single adapter boundary (`UniversalTranslator`) per `WORK.md` §7 until its musical counterpart (`Triptych::Libretto`) is specified.
4. **Promote `LLMKit` to `Triptych::LLM`:** Move `lib/writers_room/llm_kit*` to `lib/triptych/llm/` and extend its completion helper with OpenAI/OpenRouter `tools:` schema passthrough + `tool_calls` parsing (lifting the battle-tested 40-line wrapper from SCY-050's `SavvyOpenrouter` integration). Every AI service in Triptych (`StoryArchitect`, `StreamingSceneDirector`, `Lyrics::AnalysisService`, `Production::SessionAgent`) then shares one model/preset/fallback/cost-tracking stack.

### 2.2 Narrative → Music Bridges

Once inside `Triptych::Narrative`, narrative artifacts connect directly to catalog records:
- `Narrative::Project` gains optional `belongs_to :album, class_name: "Triptych::Album"` and `Narrative::Scene` gains optional `belongs_to :work, class_name: "Triptych::Work"`.
- Divination draws (`Tarot::SpreadEngine` + `FractalWave`/`AlmanacCoordinate` from the `fractal-almanac` review) emit structured **narrative stances** (archetype, voice, tension, hexagram line modulation) consumable by both **Lyric Writing** (§3) and **Prompt Composition** (§4).

---

## 3. Lyric Writing Workspace (`Triptych::Lyrics`)

Rebuilds the hierarchical document model from `lyric_studio` (`Document → Section → Line → Word` + typed `Link`s) directly on VAMP's live `Obj` and `Conx` tables, while eliminating `lyric_studio`'s per-word LLM credit drain and adding first-class **Work versioning (`canonical`, `alt`, `ext`, `draft`)**.

### 3.1 Hierarchical Document & Version Model (`Obj` / `Conx` Bridge)

Every node inside a lyric document stamps `group_id = document.id`, allowing an entire 4-level `Document → Section → Line → Word` tree plus all `Link` edges (`Conx.where(parent_id: document.id)`) to hydrate in **two indexed SQL queries** with zero N+1 lookups:

- **`Triptych::Lyrics::Document < Obj`** (`type = "Triptych::Lyrics::Document"`)
  - **Work Binding & Version Kinds:**
    - `owner_id`: `Triptych::Work#id.to_s` (optional for unbound scratchpad songs).
    - `frmt` (`version_kind`): **`"canonical"` | `"alt"` | `"ext"` | `"draft"`**:
      - **`canonical`**: The authoritative lyric sheet for a `Work` (at most **one** `canonical` document per `work_id`; `promote_to_canonical!` atomically demotes any prior canonical to `draft` and syncs `theme_tags` → `Triptych::Work#tags`).
      - **`alt`**: Alternate version of the song—specifically supporting **gender-alignment** (pronoun, title, and relational POV adjustments), vocal perspective swaps, or clean/radio variants (`data["variant_kind"] = "gender_alignment" | "pov_swap" | "clean" | "custom"`, `alt_id` = source canonical `document.id`).
      - **`ext`**: Extended arrangement version containing additional or expanded sections (e.g., extra verse, bridge reprise, extended outro coda) linked back to the canonical `alt_id`.
      - **`draft`**: Exploratory working versions (unlimited per `Work`).
  - **Fields:** `name` (title), `status` (`"draft" | "revising" | "locked"`), `content` (compiled canonical markdown/plain text cache), `summary` (variant rationale / notes), `data` (`{ take_id, narrative_scene_id, prompt_preset_id, theme_tags: [], bpm, key, meter, line_count, word_count }`), `settings` (`{ stance_metadata: {}, active_controls: {} }`).
- **`Triptych::Lyrics::Section < Obj`** (`type = "Triptych::Lyrics::Section"`)
  - `parent_id = document.id`, `group_id = document.id`, `seq` (0-based section order).
  - `frmt` (`section_kind`): `"intro" | "verse" | "pre_chorus" | "chorus" | "hook" | "bridge" | "interlude" | "outro" | "coda"`.
  - `name`: display header (e.g., `"Verse 1"`, `"Bridge (Extended)"`), `loc_id`: optional `Triptych::Section#id.to_s` binding the lyric section to a real detected audio section + bar/second span, `content`: joined section text, `data`: `{ bar_count, target_syllables_per_line, section_hash, is_extended_addition }`.
- **`Triptych::Lyrics::Line < Obj`** (`type = "Triptych::Lyrics::Line"`)
  - `parent_id = section.id`, `group_id = document.id`, `seq` (0-based line index within section).
  - `content`: full line text; `data`: `{ line_hash, syllable_count, stress_pattern, rhyme_key, bar_span, start_beat }`.
- **`Triptych::Lyrics::Word < Obj`** (`type = "Triptych::Lyrics::Word"`)
  - `parent_id = line.id`, `group_id = document.id`, `seq` (0-based token index within line).
  - `name`: surface token (preserving punctuation/casing, e.g., `"harbor,"`), `content`: normalized lowercase lexical stem (`"harbor"`).
  - `data`: `{ char_start, char_end, syllables, stress, rhyme_tail, pos_hint, gender_role, locked }` (`gender_role` marks pronouns/terms of address/character nouns so `alt` gender-alignment transforms can highlight and verify every shifted word and its downstream rhyme impact!).
- **`Triptych::Lyrics::Link < Conx`** (`type = "Triptych::Lyrics::Link"`)
  - `parent_id = document.id`, `src_id` = source `Word#id` (or `Line#id`), `dst_id` = target `Word#id` (or `Line#id`), `name` (`kind`): `"end_rhyme" | "internal_rhyme" | "motif" | "entity_ref" | "gender_alignment" | "callback" | "alliteration"`, `data`: `{ label, confidence, cascade_warning }`.

### 3.2 Deterministic Parser + Batched LLM Service (`Triptych::Lyrics::AnalysisService`)

1. **Zero-LLM Synchronous Structure Parse (`Lyrics::DocumentParser`, <5 ms):**
   - Splits raw markdown/bracketed lyric text (`[Verse 1]`, `[Chorus]`, blank-line stanzas) into `Section → Line → Word` records in a single DB transaction, computing deterministic English vowel-cluster/suffix syllable counts, phonetic rhyme tails, pronoun/gender-token flags, and `SHA256` `line_hash`es **with zero LLM calls**. Editing text in Writing Mode never blocks on or bills an API.
2. **Stanza/Document-Batched AI Analysis (`analyze_document`, 1 LLM call per dirty run):**
   - Sends only dirty sections (matched via `section_hash`/`line_hash`) in **one structured JSON prompt** via `Triptych::LLM` (`SavvyOpenrouter`), returning refined stress scans, slant/internal rhyme & motif `Link` edges, and `theme_tags` (synced to `Triptych::Work#tags` when `canonical`).
3. **Version Generators (`derive_alt_version!`, `derive_ext_version!`):**
   - **Gender-Aligned / POV `alt` Generator (`derive_alt_version!`):** Clones a `canonical` (or `draft`) `Document` into `version_kind: "alt"`, identifies all `gender_role`-tagged `Word`s and any rhyme `Link`s anchored on them, and performs **1 holistic LLM pass** so pronoun/noun shifts preserve syllable count, natural phrasing, and rhyme partners (rather than naive find-and-replace breaking rhymes like *"her" / "blur"*). Records `gender_alignment` `Link` edges back to altered lines for instant visual diffing in Revision Mode.
   - **Extended Arrangement `ext` Generator (`derive_ext_version!`):** Clones the base `Document` into `version_kind: "ext"` and composes requested additional sections (e.g., `["Verse 3", "Bridge", "Outro Coda"]`) matched to the existing document's meter, rhyme scheme, motif vocabulary, and active `Triptych::Prompts` controls, marking added sections with `is_extended_addition: true`.
4. **Targeted Batch Revisions (`suggest_revisions`):** Batches blank-fills (`[___]`), syllable/meter tightening against `Take#bpm`, or word/line alternatives into one JSON call with cascade-impact notes across `Link` edges.

### 3.3 Workspace UI (`/trip/lyrics` & `/trip/works/:work_id/lyrics`)

- Phlex Night Cyclorama full-page component + `triptych--lyric-studio` Stimulus controller.
- **Work Version Switcher Bar:** Instant pill tabs per `Work` — **`CANONICAL`** · **`ALT` (e.g. Gender-Aligned)** · **`EXT` (Extended)** · **`DRAFTS (n)`**, plus one-click **"Promote to Canonical"**, **"Fork → Gender-Aligned Alt"**, and **"Fork → Extended (+Sections)"**.
- **Three Panes:**
  - *Left:* Work & Audio Section Strip (section list `[Intro, Verse 1, Chorus…]` with bar/syllable summary + optional `Take` audio section mapping).
  - *Center:* **Writing Mode** (clean bracketed-section editor with live client-side line/syllable counters) ↔ **Revision Mode** (section cards → numbered lines with syllable/stress/rhyme-key badges → clickable `Word` tokens highlighting connected rhyme/motif/gender-alignment `Link`s).
  - *Right:* Embedded **Prompt Controls Drawer** (`MetaphorDensity`, `MeterStrictness`, `RhymeObliqueness`, `Perspective`) + AI Co-Writer Actions (`Analyze Links & Meter`, `Fill Blanks / Revise`, `Generate Alt / Ext`) + **Linked Entities & Cascade Impact** inspector.

---

## 4. Prompt Composition Studio (`Triptych::Prompts`)

Currently three separate prompt mechanisms coexist across the workspace:
1. **`WritersRoom::Directable`** (`config/writers_room.controls.yml` — continuous/categorical behavioral dials + presets).
2. **`PromptControls` gem** (the canonical library version of `Directable`, adding `:bipolar` scales, hypermedia discovery, and `ControlSkillMemory` few-shot learning).
3. **`Vamp::PromptGenerator` / `GenerativePrompt`** (corpus-derived musical dimensions: `feel`, `tempo_feel`, `chord_language`, `tension_mechanism`, `bass_role`, `tone`, `dynamic_shape` interpolated into `{{placeholder}}` templates).

### 4.1 Unified Architecture

Standardize on **`PromptControls`** inside `Triptych::Prompts`, folding `Directable` into it (keeping a thin `Directable` shim for legacy WR callers) and adding template slot interpolation from `GenerativePrompt`:

- **`Triptych::Prompts::Template < Obj`** (`type = "Triptych::Prompts::Template"`): Named prompt blueprints (`frmt` = domain: `lyrics | music_gen | visual_art | narrative | daw_producer`, `content` = template body with `{{slot}}` interpolation, `data` = `{ active_controls: {}, target_tool: ... }`).
- **`Triptych::Prompts::Preset < Obj`** (`type = "Triptych::Prompts::Preset"`): Saved combinations of control values + slot selections (e.g., `"Sparse Nocturne Ballad"`, `"Motorik Krautrock Drive"`, `"Watercolor Noir Tarot"`), YAML-importable/exportable under `data/prompts/`.
- **`Triptych::Prompts::SkillExample < Obj`** (`type = "Triptych::Prompts::SkillExample"`): Persistence backing `PromptControls::ControlSkillMemory`. Whenever you mark a generated stanza, Darkroom audio clip, or MIDI pattern as a **Keeper**, its `(control_values, rendered_prompt, output_excerpt_or_asset_ref)` is recorded so future prompt builds at nearby dial values inject real winning examples automatically.

### 4.2 Domain Control Packs (`config/prompt_controls/*.yml`)

| Pack | Key Controls / Dials | Primary Consumers |
|---|---|---|
| `lyrics.yml` | `MetaphorDensity` (0..10), `MeterStrictness` (0..10), `RhymeObliqueness` (perfect↔slant), `Perspective` (categorical), `Vernacular` (-1..1) | `Triptych::Lyrics` |
| `music_palette.yml` | `ArrangementDensity` (0..10), `RhythmicPocket` (laid_back↔pushed), `HarmonicTension` (0..10), `BassRole`, `GuitarTone`, `DynamicArc` (ported from `Vamp::PromptGenerator`) | `Darkroom` (`music_generator`: ACE-Step, MiniMax `music-01`) & `Production` MIDI tools |
| `visual_deck.yml` | `LineworkWeight`, `PaletteTemperature`, `SymbolismLiteralness`, `SuitStyleFrame` (`WORK.md` §1 `tarot_prompts.yml` `subject + frame + style` composer) | `Darkroom` (`text_to_image` / `Batch`) |
| `producer.yml` | `Autonomy` (suggest_only ↔ execute_and_verify), `MixAesthetic` (transparent ↔ saturated), `Humanization` (grid_tight ↔ loose_pocket) | `Triptych::Production` session agent |

### 4.3 Prompt Composer UI (`/trip/prompts` + Embeddable Drawer)

Works both as a standalone laboratory for crafting/testing prompts (previewing the exact compiled prompt text + token count + skill-memory anchors) and as an **embedded control drawer** inside Lyric Workspace, Production Console, and Darkroom Job Launcher.

---

## 5. Agentic DAW Production, Ear-Tuned Presets & Library Replay (`Triptych::Production` + `Vybz`)

This slice delivers the core studio loop: **co-configure REAPER alongside an agent → dial in sounds by ear → capture presets and workflows → replay them reliably across the song library.**

### 5.1 Side-by-Side Co-Pilot Sessions & Live REAPER Diffing

When a human engineer and an LLM agent share a live REAPER project, chat-only state (like `/studio/assistant`'s cookie history) breaks immediately because the human makes edits in REAPER between messages.

#### Persistence Models
- **`Triptych::ProductionSession`** (`triptych_production_sessions`)
  - `work_id` (optional), `take_id` (optional), `scythe_instance` (default `"default"`), `rpp_path` (path to `.RPP` project), `tool_profile` (default `"dsl_production"`), `prompt_preset_id`, `last_reaper_snapshot` (JSON), `status` (`active | paused | archived`).
- **`Triptych::ProductionTurn`** (`triptych_production_turns`)
  - `production_session_id`, `role` (`user | assistant | system_diff`), `content`, `reaper_diff_before` (JSON — changes you made in REAPER since the last turn!), `tool_calls` (JSON array: `{ id, name, args, result, duration_ms, undo_label }`), `status` (`queued | running | succeeded | failed`), `model_slug`, `cost`.

#### The Co-Working Execution Loop (`Triptych::Production::TurnRunner`)

```mermaid
sequenceDiagram
    participant Human as Human (REAPER + Browser)
    participant UI as Triptych Production UI
    participant Job as ProductionTurnJob (Solid Queue)
    participant Scythe as Scythe.bridge (FileBridge v2)
    participant REAPER as Live REAPER

    Human->>REAPER: Tweaks Vocal ReaEQ & ReaComp by ear, mutes scratch track
    Human->>UI: "Copy that vocal chain to Backing Vocals and generate a 16th-note arp in chorus 1"
    UI->>Job: Enqueue ProductionTurnJob(turn_id)
    Job->>Scythe: Snapshot(GetAllTracksInfo, GetTempo, GetTimeSignature, FX summary)
    Scythe->>REAPER: Read state
    Job->>Job: Diff vs session.last_reaper_snapshot → inject [Human REAPER Edits] context note
    Job->>Scythe: call("Undo_BeginBlock")
    loop Up to 10 tool iterations (streamed via Triptych::ProductionChannel)
        Job->>UI: Broadcast assistant thought + tool_call start
        Job->>Scythe: Execute Scythe / Vybz tool (e.g. capture_track_preset → apply_preset → midi_generate_arpeggio)
        Scythe->>REAPER: Mutate project
        Job->>UI: Broadcast tool_call result + updated track badges
    end
    Job->>Scythe: call("Undo_EndBlock", "Triptych Turn #42", -1)
    Job->>Scythe: Re-snapshot → update session.last_reaper_snapshot
    Job->>UI: Broadcast turn complete
```

Key co-working guarantees:
- **Automatic Human-Edit Awareness:** Before every LLM call, `ProjectDiffer` compares a fast batched bridge read (`GetAllTracksInfo`, tempo/time-sig, selected track FX counts/hashes) against `last_reaper_snapshot` and prepends a concise `[Since last turn, user modified in REAPER: ...]` block. You never have to explain manual tweaks to the agent.
- **Single-Step `Ctrl+Z` Safety:** Every mutating turn wraps its tool calls in Scythe's `undo_begin_block` / `undo_end_block` so one Undo inside REAPER cleanly reverts the agent's entire turn.
- **Ragnar Grounding:** Retrieves from `:scythe_bridge` (168 composite/DSL chunks indexed in SCY-051) plus REAPER scripts corpus when non-standard ReaScript actions are requested.
- **Dedicated Single-Concurrency Queue:** Interactive turns and batch jobs share `queue_as :reaper_bridge` keyed by `scythe_instance` so two jobs never fight over `owner.json` or interleave mutations on the same REAPER instance.

### 5.2 Ear-Tuned Preset Capture & Deployment (`Vybz::Preset`)

When you tune an EQ, compressor, synth, or full vocal bus by ear in REAPER, you rarely save a named `.RPL` preset inside every plugin UI. Scythe `0.9.1` **already exposes both ReaScript mechanisms** needed to capture ear-tuned state directly over the bridge:

1. **Normalized Parameter Vector (`TrackFX_*` batch read):**
   - Calls `TrackFX_GetFXName`, `TrackFX_GetPreset`, `TrackFX_GetEnabled`, `TrackFX_GetNumParams`, then batches `TrackFX_GetParamNormalized` + `TrackFX_GetParamName` + `TrackFX_GetFormattedParamValue` via `Scythe.bridge.call_batch`.
   - **Strengths:** Human-readable JSON, diffable ("threshold -18.4 dB, ratio 4:1"), supports **semantic parameter overrides** when deploying to another song (e.g., *"load my Drum Bus ReaComp preset, but back off wet mix to 70%"*), and resilient across minor plugin versions.
2. **REAPER State Chunk (`GetTrackStateChunk` / `SetTrackStateChunk`):**
   - Extracts either the `<FXCHAIN ...>` block (for plugin chains) or the sanitized `<TRACK ...>` state chunk (with `<ITEM ...>` blocks, `TRACKID` GUIDs, and hardware-specific outputs stripped).
   - **Strengths:** Captures **opaque binary VST3/CLAP internal state** (wavetables, impulse response paths in convolution reverbs, internal modulation matrices) and multi-plugin pin/sidechain routing that parameter indices alone cannot see.

#### `Vybz::Preset` + `Triptych::StudioPreset` Design
- **Domain class (`vendor/vybz/lib/vybz/preset.rb`):** Pure-Ruby value object + capture/apply service over any `Scythe.bridge`-compatible client.
  - `kind`: `:single_fx` | `:fx_chain` | `:track_template`
  - Stores **both** representations: `fx_manifest` (ordered plugins + normalized params + formatted display values for LLM inspection/tweaking) **and** `raw_fxchain_chunk` (exact `<FXCHAIN>` text for 100%-faithful binary recall).
  - `Preset.capture_track(bridge, track_ref, kind: :fx_chain)` → `Vybz::Preset`
  - `preset.apply_to_track(bridge, track_ref, mode: :replace | :append, param_overrides: {})` → applies `<FXCHAIN>` chunk (or `TrackFX_AddByName` + batched `TrackFX_SetParamNormalized` when `mode: :append` or chunk-free), then applies any `param_overrides`.
- **Persistence (`Triptych::StudioPreset`, `triptych_studio_presets` + YAML mirror in `data/presets/`):**
  - Indexed by `slug`, `name`, `kind`, `target_role` (`vocals | backing_vocals | drums | bass | guitar | keys | master | send_fx`), `style_tags`, `payload` (serialized `Vybz::Preset`), `source_work_id` (provenance: *"tuned on Song X"*), `notes`.
  - Exposed to the session agent as 4 high-level tools: `preset_capture_from_track`, `preset_list`, `preset_inspect`, `preset_apply_to_track`—plus one-click **"Capture FX"** / **"Apply Preset"** buttons in the Production UI track inspector.

### 5.3 Assisted MIDI Generation & Section-Aware Composition

Bridges Triptych's musical metadata (`Take#bpm`, `Take#time_signature`, `Section` start/end/bars, `LyricLine` rhythm/chords) with `Vybz::Techniques` and Scythe's `MidiGeneration` category (SCY-027):

- **Project Scaffolding from Catalog (`Production::ProjectScaffolder`):** Given a `Triptych::Take` (e.g., one of the 9 multitrack stem takes or 28 master takes), one command sets REAPER's BPM/time-signature, stamps named REAPER regions/markers from `Take#sections` (`Intro`, `Verse 1`, `Chorus`), creates role-named tracks, and places stems accurately on the timeline. *(Punchlist upgrade included in P1: add a 15-line `InsertMediaOnTrack(track_index, file_path, position_sec)` Lua composite to Scythe so stem placement never perturbs the user's edit cursor or track selection.)*
- **Section-Aware MIDI Co-Writing:**
  - Fix Vybz's broken `Coltrane` 2.1.5 namespace references (`Coltrane::Theory::*` → flat `Coltrane::Chord` / `Coltrane::Progression`, already flagged in `PUNCHLIST.md`) so harmonic progression + voice-leading tools work natively.
  - Agent & UI helpers generate chord beds, basslines, arpeggios, and Euclidean drum patterns scoped to named `Triptych::Section`s (converting bars/beats → project seconds via `Take` tempo map, inserting via `Scythe::Tools::MidiGeneration.insert_notes` at 200 notes/batch, and optionally applying groove/humanization via `Vybz::Techniques` or `dsl_quantize`).
  - Conversely, **`midi_capture_pattern`** reads notes back out of a MIDI item you edited by hand in REAPER so the agent can transpose, vary, or paste that exact motif into Chorus 2 and Outro.

### 5.4 Workflow Capture & Batch Replay Across the Song Library (`Vybz::Recipe`)

Once a side-by-side session achieves a mix/production setup you trust by ear, you save it as a repeatable **Workflow** and apply it across an `Album`, `StyleCohort`, or filtered set of `Work`s/`Take`s.

#### `Vybz::Recipe` (Declarative, Replayable Pipeline)
Stored in `Triptych::Workflow` (`triptych_workflows` + `data/workflows/*.yml`) and executed via **`Ops::Pipe`** (`Ops::Operation` per step with `Success`/`Failure` short-circuiting):

```yaml
slug: night-cohort-stem-mix-v1
description: Stem setup, LUFS-matched gain staging, ear-tuned vocal/drum/master chains, and -14 LUFS master render
requires_roles: [vocals, drums, bass, backing]
steps:
  - op: project_init
    template: blank_48k
    bpm: "{{take.bpm}}"
    time_signature: "{{take.time_signature}}"
    markers_from: take_sections
  - op: import_stems
    role_map: { vocal: vocals, drums: drums, bass: bass, backing: backing }
  - op: gain_stage_lufs          # Uses Scythe audio_analysis (take_loudness) → pre-FX item gain!
    targets: { vocals: -18.0, drums: -16.0, bass: -18.0, backing: -20.0 }
  - op: apply_preset
    preset: night-vocal-chain-v1
    track_role: vocals
  - op: apply_preset
    preset: punchy-bus-drums-v1
    track_role: drums
  - op: create_bus_send          # Uses Scythe bus_routing category
    from_roles: [vocals, backing]
    bus_name: Plate Verb
    preset: dark-plate-send-v1
    send_db: -14.0
  - op: apply_preset
    preset: master-glue-14lufs-v1
    track: master
  - op: agent_checkpoint         # Optional bounded LLM pass (e.g. "check vocal/music spectral balance")
    enabled: false
    max_adjust_db: 2.0
  - op: save_rpp
    path: "storage/productions/{{workflow.slug}}/{{work.slug}}_{{take.id}}.RPP"
  - op: render_master            # Uses Scythe::RenderJob + Vybz::AI::Tools::AudioAnalysis QC
    format: flac
    qc: { max_true_peak_dbtp: -0.8, target_lufs: -14.0, tolerance_lu: 1.5 }
```

Why **`gain_stage_lufs`** is critical for cross-library replay: copying compressor/saturator presets across 28 songs only sounds consistent if the input hitting the threshold is level-matched first. Combining Scythe's `take_loudness` composite (SCY-054) with `Vybz::Preset` solves the #1 failure mode of batch preset deployment.

#### Governance, Canary Testing & Batch Execution
- **Session → Recipe Distiller (`Production::RecipeExtractor`):** Inspects a `ProductionSession`'s `ProductionTurn` history + final REAPER track/FX/routing state and drafts a clean `Vybz::Recipe` (collapsing trial-and-error edits into idempotent final state), ready for review.
- **`Leashed` Guardrails:** Batch runs pass through a `Leashed` ruleset:
  - Never overwrite an existing `.RPP` with manual edits (`mtime` > last run) without explicit `force_overwrite` approval.
  - Enforce bounded parameter drift (`max_adjust_db`) on any `agent_checkpoint` step.
  - **Mandatory Canary Gate:** A new/modified `Workflow` must complete a **1-song Canary `WorkflowRun`** and be marked `approved` by the user (with instant A/B playback between original `Take` and rendered output in Triptych's player) before batch fan-out (`WorkflowBatch`) unlocks for the full song library.
- **Persistent `.RPP` Artifacts + Catalog Registration:** Every `WorkflowRunItem` (`triptych_workflow_run_items`) saves its `.RPP` project on disk *and* optionally registers the rendered master back into Triptych (`Take` variant or `AlbumVariant`)—so after batch-processing 28 songs, you can audition all 28 in Triptych, flag the 3 songs that need custom ear tweaks, click **"Open in REAPER + Co-Pilot"**, adjust them side-by-side, and re-render.

---

## 6. Darkroom Integration: UI vs Engine API vs VAMP Host API

### 6.1 Architectural Question

Darkroom (`engines/darkroom`) now supports multi-provider (Replicate + OpenRouter) tools, job-chained `Pipeline`s, rate-limit-aware `Batch`es, local asset downloads, and `Vent::EventBus` events. Should we:
1. Build out Darkroom's own front-end as the main pipeline UI?
2. Expose a pipeline/batch API **directly from Darkroom** for other engines to call?
3. Expose the API **through the VAMP host app** instead?

### 6.2 Evaluation & Verdict

| Option | Assessment | Verdict |
|---|---|---|
| **1. Build out Darkroom UI as primary creative front-end** | Darkroom knows about *models, ports, predictions, and $/run*, not `Work`s, `Take`s, `Section`s, `LyricEntry`s, or tarot `Spread`s. Putting creative workflows in Darkroom's UI would either duplicate Triptych context or force constant tab-switching and manual file copying. | **Keep Darkroom's UI strictly as the Ops/Catalog Backplane** (enabling/syncing models, reviewing ports, inspecting failed predictions, cost benchmarking). |
| **2. Provide the API through VAMP host (`Vamp::MediaPipelineApi`)** | Makes VAMP the middleman between Triptych and Darkroom. When Triptych extracts into its own Rails app, every call site breaks because the orchestration layer lives in the host being left behind. Also inflates VAMP's root `app/` layer. | **Reject.** VAMP should only hold thin *boot wiring* (`config/initializers/darkroom.rb`, DB config, `Vent` bus), never the API contract. |
| **3. Darkroom owns `Darkroom::PublicApi` (Ruby) + `/darkroom/api/v1/*` (JSON HTTP), consumed via `Triptych::Adapters::MediaGen`** | Clean single-owner contract. **In-process today:** `Adapters::MediaGen` calls `Darkroom::PublicApi` directly (zero HTTP overhead, shared Solid Queue + `Vent::EventBus` completion events). **Post-extraction tomorrow:** Darkroom stays in VAMP (or runs standalone) as your shared LAN media-generation appliance, and `Adapters::MediaGen` flips `transport: :http` with zero changes to Triptych services or UI. **Bonus:** Directly fulfills and supersedes the standalone Tarot Generator API contract in `WORK.md` §1! | **Adopt (Recommended).** |

### 6.3 The `Darkroom::PublicApi` / `/darkroom/api/v1` Contract

Add a ~150-line facade in `engines/darkroom/lib/darkroom/public_api.rb` + a thin `Darkroom::Api::V1` controller namespace:

- **`Darkroom::PublicApi.list_tools(capability: nil)`** → available tool slugs, port schemas, enabled models, and `price_hint`s.
- **`Darkroom::PublicApi.run_tool(tool_slug:, input:, model_slug: nil, caller_ref: {})`** → `{ prediction_id, status, outputs }` (sync if OpenRouter, async `Prediction` if Replicate).
- **`Darkroom::PublicApi.run_pipeline(slug_or_steps:, initial_params:, caller_ref: {})`** → creates or resolves an ad-hoc/named `Darkroom::Pipeline`, launches `PipelineExecutor`, tags `caller_ref` (`{ engine: "triptych", record_type: "Triptych::Take", record_id: 42, purpose: "stem_transcribe" }`).
- **`Darkroom::PublicApi.run_batch(tool_slug:, items:, model_slug: nil, name:, caller_ref: {})`** → creates `Darkroom::Batch` + runs `BatchExecutor` (covers the 78-card tarot deck generation from `WORK.md` §1 + multi-track album art batches).
- **`Darkroom::PublicApi.run_status(kind:, id:)`** → normalized status, progress `{ done, total, failed }`, local file paths (`asset.local_path`), and manifest JSON.
- **Completion Delivery:** Emits `Vent::EventBus` event `darkroom.<prediction|pipeline|batch>.completed` **including `caller_ref` and local `asset_paths`** (in-process) + optional `webhook_url` POST (HTTP mode when extracted). `Triptych` registers one subscriber (`Triptych::Adapters::MediaGen::CompletionSubscriber`) that routes finished assets to the originating `LyricEntry`, `Work`, `Spread` deck, or `ProductionSession`.

### 6.4 Concrete Triptych × Darkroom Pipelines

1. **Vocal Stem → Lyric Workspace (`transcriber`)**: `Triptych::Stem(role: "vocal")` → Darkroom `transcriber` → `LyricEntry` draft pre-segmented against `Take#sections`.
2. **Prompt + Lyrics + Reference Take → Scratch Audio Ideation (`music_generator`)**: Compiles `Triptych::Lyrics` + `Triptych::Prompts` (`music_palette.yml`) + optional `Take` `reference_audio` → Darkroom `ace-step` / `minimax/music-01` → saves local audio → offers **"Audition in Triptych"** or **"Drop onto Scratch Track in REAPER"** (via Scythe).
3. **Tarot Style-Pack & Deck Batch (`text_to_image` Batch)**: Replaces `WORK.md` §1's hypothetical external generator—Triptych composes `tarot_prompts.yml` style variations via `Triptych::Prompts`, submits a 78-item `Darkroom::PublicApi.run_batch`, exports `manifest.json` + `.webp` files, and imports the deck.
4. **Release / Cut Cover Art (`text_to_image` → `upscaler` Pipeline)**: Feeds `Work` theme tags + audio energy/spectral fingerprint into a 2-step Darkroom pipeline when publishing a `Cut` or `Album`.

---

## 7. Overlap Audit & Pare-Down Plan

To keep the architecture sharp rather than accreting duplicate layers, the following consolidations apply:

| Capability | Overlapping Pieces Found | Canonical Choice | Pare-Down Action |
|---|---|---|---|
| **Assistant / DAW Chat** | `Studio::AssistantController` + `ChatService`, `Vybz::AI::Orchestrator`, `WritersRoom::SpecsController#chat` | **`Triptych::Production` (`TurnRunner`)** + **`Triptych::Narrative` (`StoryArchitect`)** sharing `Triptych::LLM` | Freeze `Studio::Engine` assistant; deprecate `Vybz::AI::Orchestrator` regex router and `Vybz::AI::Roles::*` prompt stubs once recipes/presets land. |
| **LLM Client & Model Resolution** | `Studio::LLMClient`, `VampLLM`, `RagnarLLM`, `WritersRoom::LLMKit`, `Vybz` `RubyLLM` boot | **`Triptych::LLM` (promoted `LLMKit`) backed by `SavvyOpenrouter`** | Add `tools:` support to `Triptych::LLM`; strip eager `RubyLLM`/`ENV.fetch("OPENROUTER_API_KEY")` from `vendor/vybz/lib/vybz.rb` so `require "vybz"` is lightweight and offline-safe. |
| **Prompt Dials & Templates** | `WritersRoom::Directable`, `PromptControls` gem, `Vamp::PromptGenerator` (`GenerativePrompt`) | **`Triptych::Prompts` built on `PromptControls`** | Alias `Directable` → `PromptControls`; port `PromptGenerator`'s 9 musical dimensions into `config/prompt_controls/music_palette.yml`. |
| **Agent / Workflow Frameworks** | `Subtext` (`Guise::Actor`), `Guise` CLI, `Ops`, `Leashed`, `Chi`, `BigRig`, `Vybz::AI::Agent` | **`Subtext`/`Guise` (runtime & CLI MCP) + `Ops::Pipe` (deterministic recipes) + `Leashed` (gates)** | Do **not** add `Chi` or `BigRig` to Triptych. Trim `mgmt`/`tty-*` CLI boot from `vybz.gemspec` default require. |
| **Tarot / Media Generator API** | `WORK.md` §1 bespoke Generator spec vs `Darkroom::Batch` + `scripts/darkroom_tarot_batch.rb` | **`Darkroom::PublicApi` (`run_batch` + manifest exporter)** | Retire separate Generator server assumption; Darkroom *is* the generator. |
| **Lyric Persistence** | `prj/lyric_studio` (`Obj`/`Conx` host STI) | **`triptych_lyric_*` tables** | Archive `prj/lyric_studio` after harvesting Phlex markup + prompt shapes. |

---

## 8. Phased Implementation Plan

Tracker: [`AGENTIC_PRODUCTION_TRACKER.md`](AGENTIC_PRODUCTION_TRACKER.md). Execution order places **Prompt Composition + Lyric Studio immediately after Phase 0** per approved plan, using VAMP's in-place `objs` / `conxs` / `triptych_*` schema in `storage/db/primary` throughout.

### Phase 0 — `Obj`/`Conx` Schema Bridge, Extraction Seams, `Triptych::LLM` & `Triptych::Narrative` Merge
- Add plain `Obj < ApplicationRecord` and `Conx < ApplicationRecord` base models in VAMP (`app/models/obj.rb`, `app/models/conx.rb`) with UUID primary keys, `data`/`settings` JSON helpers, and standalone test shims.
- Create `Triptych::Adapters::{Daw, MediaGen, Rag, Publishing}` facades.
- Promote `WritersRoom::LLMKit` → `Triptych::LLM` with `SavvyOpenrouter` chat + tool-calling passthrough (`tools:`, `tool_calls`).
- Execute the scripted `WritersRoom` → `Triptych::Narrative` consolidation (`WORK.md` §3), merge routes under `/trip/narrative`, make `Account` optional, fix the `Backbeat` Zeitwerk warning, and remove shadow route files.
- **Trim Vybz boot:** Make `vendor/vybz` lazy-load `RubyLLM`/`mgmt` (no `OPENROUTER_API_KEY` crash on require) and fix `Coltrane` 2.1.5 constant paths (`PUNCHLIST.md`).

### Phase 1 (was Phase 3) — Prompt Composition Studio & Hierarchical Lyric Workspace (`Triptych::Prompts` + `Triptych::Lyrics`)
- Implement `Triptych::Prompts` (`Control`, `ControlRegistry`, `PromptBuilder` with `{{slot}}` interpolation, `Preset`, `SkillMemory`, `Obj`-backed `Template`/`Preset`/`SkillExample`, `Directable` compatibility bridge, and domain YAML control packs `lyrics.yml`, `music_palette.yml`, `visual_deck.yml`, `producer.yml`) + Night Cyclorama `/trip/prompts` UI & embeddable drawer.
- Implement `Triptych::Lyrics` hierarchical models on `Obj`/`Conx` (`Document → Section → Line → Word` + `Link < Conx`), 2-query `group_id` tree loader, deterministic `DocumentParser` (sections, lines, words, syllables, rhyme tails, gender-role token tagging), **`canonical` / `alt` / `ext` / `draft`** version lifecycle per `Triptych::Work`, and `Work#tags` write-through.
- Implement batched `Lyrics::AnalysisService` (`analyze_document` cached by `line_hash`, `suggest_revisions`, `derive_alt_version!` for holistic meter/rhyme-preserving gender-alignment & POV variants, `derive_ext_version!` for section expansion).
- Ship Night Cyclorama `/trip/lyrics` & `/trip/works/:work_id/lyrics` Phlex UI + `triptych--lyric-studio` Stimulus controller (version switcher pills, Writing ↔ Revision modes, clickable word/rhyme/gender-alignment links, embedded Prompt Controls drawer).

### Phase 2 (was Phase 1) — Ear-Tuned Presets & Side-by-Side Production Console (`Triptych::Production`)
- Implement `Vybz::Preset` (`:single_fx`, `:fx_chain`, `:track_template` combining normalized parameter maps + `<FXCHAIN>`/`<TRACK>` state chunks) + `Triptych::Production::StudioPreset < Obj` persistence and YAML export.
- Add `InsertMediaOnTrack` Lua composite to Scythe (cursor-preserving stem placement).
- Build `Obj`-bridged `ProductionSession` + `ProductionTurn` + `TurnRunner` (`ProductionTurnJob` on concurrency-1 `:reaper_bridge` queue, `ProjectDiffer` human-edit detection, `Undo_BeginBlock`/`Undo_EndBlock` wrapping, `Triptych::ProductionChannel` live tool-trace streaming).
- Ship Night Cyclorama `/trip/production` split-pane UI (Co-Pilot Chat + Live REAPER Track/FX Inspector + One-Click Preset Capture/Apply + Section/Stem Project Scaffolder + Assisted MIDI tools).

### Phase 3 (was Phase 2) — Workflow Capture & Batch Song-Library Replay (`Vybz::Recipe`)
- Implement `Vybz::Recipe` schema + `Ops::Pipe` step operations (`project_init`, `import_stems`, `gain_stage_lufs` via `take_loudness`, `apply_preset`, `create_bus_send`, `save_rpp`, `render_master` + QC).
- Build `RecipeExtractor` (distills a `ProductionSession` into a clean `Workflow`).
- Wire `Leashed` safety rules + mandatory **1-song Canary Gate** with A/B playback in Triptych.
- Build `Obj`-bridged `Triptych::Production::Workflow` / `WorkflowRun` / `WorkflowRunItem` + batch runner across `Album`s, `StyleCohort`s, and filtered `Take`s, registering rendered outputs and saving per-song `.RPP` files.

### Phase 4 — `Darkroom::PublicApi` & Cross-Engine Creative Pipelines
- Add `Darkroom::PublicApi` + `/darkroom/api/v1/*` + `caller_ref` event correlation (`Vent::EventBus` + optional webhook for post-extraction HTTP mode); wire `Triptych::Adapters::MediaGen`.
- Connect the 4 creative pipelines: Vocal Stem → `transcriber` → `Lyrics::Document`; `Lyrics` + `Prompts` + `Take` → `music_generator` → REAPER scratch track / draft `Take`; Tarot style-pack `Batch` + manifest deck importer; `Cut`/`Album` cover-art pipeline.

### Phase 5 — Pare-Down, Schema Promotion & Standalone Extraction Readiness
- Audit and remove unused `Vybz::AI::Roles`/`Orchestrator` stubs; freeze `Studio::Engine` for separate reanalysis.
- Execute deferred schema punchlist items (dedicated `triptych_*` tables replacing `Obj`/`Conx` bridges where desired) as part of the standalone `triptych` Rails-app extraction spec.

---

## 9. Decisions Record

| ID | Decision | Resolution |
|---|---|---|
| **D-AP-1** | `WritersRoom` target namespace | **DECIDED:** `Triptych::Narrative` (routes under `/trip/narrative`; transitional `WritersRoom` / `WR` aliases retained) |
| **D-AP-2** | Database & schema strategy during build-out | **DECIDED:** Use VAMP's existing `storage/db/primary` schema in place (`objs`, `conxs`, and existing `triptych_*` tables via `Obj`/`Conx` base classes); log all dedicated schema additions to `PUNCHLIST.md` for post-build / extraction |
| **D-AP-3** | Lyric document structure & Work versioning | **DECIDED:** Hierarchical `Document → Section → Line → Word` (`< Obj`) + `Link` (`< Conx`), batched stanza/doc LLM calls only, with **`canonical`** (1/work), **`alt`** (e.g. gender-alignment), **`ext`** (extended sections), and **`draft`** versions |
| **D-AP-4** | Phase execution order | **DECIDED:** Phase 0 (Foundation + WR merge) → **Phase 1 (Prompts + Lyrics)** → Phase 2 (Production + Presets) → Phase 3 (Workflows + Batch) → Phase 4 (Darkroom API) → Phase 5 (Extraction prep) |
| **D-AP-5** | Preset storage source of truth | **DEFAULT:** `Obj`-backed DB rows (`Triptych::Production::StudioPreset`) + `data/presets/*.yml` YAML export/import |
| **D-AP-6** | Batch workflow `.RPP` strategy | **DEFAULT:** One saved `.RPP` per `(workflow, take)` under `storage/productions/` |
| **D-AP-7** | Darkroom ↔ Triptych transport | **DEFAULT:** `Darkroom::PublicApi` (in-process Ruby now) + `/darkroom/api/v1/*` (HTTP JSON post-extraction) behind `Triptych::Adapters::MediaGen` |
