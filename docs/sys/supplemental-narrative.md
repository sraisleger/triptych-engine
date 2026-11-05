---
type: report
name: supplemental-narrative
title: Supplemental — Narrative Runtime (WritersRoom, Subtext, Backbeat, Divination)
description: Deep dive into WritersRoom engines and services, Subtext runtime mechanics, Backbeat session bridge, and Triptych divination
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, supplemental, writers-room, subtext, backbeat, tarot, llm]
---

# Supplemental — Narrative Runtime

← [ARCHITECTURE](../ARCHITECTURE.md)

## WritersRoom service stack

| Service | Role |
|---|---|
| `SceneDirector` (`app/services/writers_room/scene_director.rb`) | Runs a scene: validates ≥2 prompted characters, activates `SubtextBehaviorEngine`, loops up to 15 turns — AI or round-robin speaker select → `RubyLLM.chat(character.configured_model)` → transcript → Subtext post-turn (events, state update, collective effects, `scene_should_end?`) → `advance_phase!` by turn progress. Tracks cost/llm_calls, formats transcript, processes `CharacterProfile::EvolutionEngine` + personality-card learning at end. |
| `StreamingSceneDirector` | Variant emitting progress (used with `SceneExecutionChannel`). |
| `StoryArchitect` | LLM consultation loop over a `StorySpec` — opens with greeting+summary+first gap question, tracks `[QUESTION_ID: N]` tags into `answered_questions`, emits `[READY_TO_GENERATE]` when `completion_pct ≥ 60`. |
| `SpecAnalyzer` | Parses an uploaded spec into `parsed_sections`/`open_questions`. |
| `ContentGenerator` | Generates characters/scenes/outline from spec `generated_entities`. |
| `TranscriptExporter` | Scene transcript → markdown/JSON export. |
| `SubtextBehaviorEngine` | See below. |
| `subtext/*` | `BehaviorStackManager` (i18n stacks), `PromptEnhancer`, `DialogTurnEngine`, `NarrativeEventTrigger`, `MemoryBridge`, `InteractionHierarchy`, `SubtextDebugInspector`. |

## SubtextBehaviorEngine (`app/services/writers_room/subtext_behavior_engine.rb`)

Per-`Project` façade over Subtext:

- `Workspace` named `project.subtext_workspace_name` (`"project-N"`).
- `register_character` → `Subtext::Agent.new(id: "character-N")` + `seed_dimensions`: `pref` (psychological metrics + archetype + arc_type), `identity` (`writers_room` group, `character` system, `content_rating`), `roles`, `cuffs` (from `character.profile.cuff_rules` — core_values/beliefs/boundaries), `interaction_aware`, `loc` (`:narrative_space`).
- `start_scene!/advance_phase!/end_scene!` drive `InteractionHierarchy` over `Scene::SCENE_PHASES` (`opening → rising_action → midpoint → climax → falling_action → resolution`).
- Dialog loop hooks: `select_speaker`, `enhance_prompt` (stack-aware), `check_narrative_events`, `update_state_from_dialog!` → `agent.recalculate_effective_state!` via `Routing::ProfileBehaviorRouter`, `apply_collective_effects!` (scene-scoped region vector).
- `scene_should_end?` — avg exhaustion >8.5 or `resolution` phase + avg anxiety >9.0.
- Persistence — `persist_state!`/`restore!` round-trip `dimension_state`, `effective_state`, `event_stream_cursor` through `WritersRoom::SubtextState` rows keyed by `subtext_agent_id`.

## WritersRoom::Engines (`lib/writers_room/engines/`)

| Sub-engine | Contents |
|---|---|
| `Engines::Dramatica` | `dramatica_engine.rb` + core (`element`, `quad`, `domain_structure`, `story_dynamics`, `throughline`, `storyform`, registries) + `characters/`, `generators/`, `illustration/`, `integration/` (`UniversalTranslator`, `TarotBridge`, `IChingBridge`). Self-described: 4 domains/16 types/64 variations/256 elements → 32,768 storyforms. |
| `Engines::Tarot` | `Deck`, `SpreadTemplates`, `AlignmentResolver`, `SpreadBuilder`, `JourneyDealer`, `SpreadEngine` (offers, cooldown-gated `generate_spread`, `full_reading` with Dramatica mapping + narrative structure). |
| `Engines::Divination` | Data + `CosmologicalClock` + `HexagramMapping` for I Ching / tarot / timewave / cycle / history datasets. |
| `Engines::Triptych` | `ManifestParser` (track/sections/variations JSON), `SectionPhaseMapper` (`intro/verse/chorus/bridge/outro` → `opening/rising_action/midpoint/falling_action/resolution` + extended kinds), `VariationResolver` (phase→style-tag→mood→fallback), `AudioNarrativeBridge` (listeners on phase change, `variation_switch` messages). |

`lib/writers_room/engines/dramatica.rb` is the barrel file loading all of the above.

## Triptych divination (`lib/triptych/divination/`)

- **`Dealer`** — `offer_cards` → `draw_spread`/`full_reading` via `WritersRoom::Engines::Tarot::SpreadEngine` (default, overridable); persists `Spread` + `SpreadCard` rows; cooldown via `last_spread_at`; `phase_trackset(phase)` → `AxisMapper` + `TracksetResolver`; `assess_transitions` → `Splice::TransitionStrategy`; `session_plan` per phase.
- **`AxisMapper`** — tarot suit → musical domain (wands→rhythm/beat, swords→voice/lyrical, cups→texture/timbral, pentacles→foundation/harmonic); card type (major/court/minor) → work/vocal/beat emphasis; reversal → inverted preferences; emits `pool_query` (work, vocal, tempo range, energy range, section kinds, stem bias, seam grades, meter) and `phase_constraints`.
- **`TracksetResolver`** — opens MED `catalog.db` **read-only**, filters `available` non-duplicate `full_mix` entries with `bpm_source='librosa'`, applies vocal/meter/tempo/work filters in SQL (≤200 rows), post-filters energy by parsing `transient_map` JSON, returns formatted candidates `{med_entry_id, title, bpm, key, energy…}`.
- **`SongReadings::Parser`** (`app/services`) — markdown readings → ordered `SongReading` rows; card slugs resolved via `data/tarot_prompts.yml` index.
- **`Splice::TransitionStrategy`** (`lib/triptych/splice/`) — compatibility assessment for meter/tempo/key/feel pairs; recommends `transition_type` (same_style, tempo_shift, crossfade, silence_fallback…) weighted by stem availability; `build_plan` descriptor. Distinct from `BridgeRenderer` — the punchlist P2-12 gap is wiring this catalog into actual renders.

## Backbeat (`lib/backbeat/`)

- **`SessionBridge.for(session)`** — memoized per session id; builds `Subtext::Workspace(:triptych_session_N)` + `Subtext::Agent(:listener_N)` with `TempoDimension`, `SectionDimension`, `EnergyDimension` and `Performance`, `Listener`, `Curator` representations; `ensure_musical_clock!` registers `Backbeat::MusicalClock` under `:musical` on the `ClockRegistry` + `Backbeat.musical_tick` alias.
- **`MusicalClock`** — `tick_section!(session:, take:, section:, …)` and `tick_beat!` publish `scale: :musical` ticks (clock_source `:musical`) onto `TickBus`; derives bar position from the take's `transient_map_path` beat times.
- **Dimensions** — `TempoDimension` (bpm, target_bpm, history, `stable?`/`drift`), `SectionDimension` (position, kind, section_count, visited), `EnergyDimension` (energy, peak, avg, `rising?`/`falling?`/`steady?` trend).
- **Representations** — `Performance` (`should_splice?`, `should_deepen?`, `should_go_wild?`, `current_state`), `Listener` (sections_heard, splices_count, `engaged?`, `receptive_to_splice?`, `note_feedback!`), `Curator` (`recommend_take`, `evaluate_seam`, `should_finalise?` — used by `SessionBridge#curated_recommendation`, currently advisory).
- **Entry points** — `SplicesController` → `on_splice(seam:)`; `BeaconsController` → `on_section_change(section:, take:)` (which calls `tick_section!`).

## LLM plumbing

- **`LLMKit`** (`lib/writers_room/llm_kit.rb`) — class-level `primary_llm`/`backup_llm`/`fallback_llm`/`default_llm`/`local_llm`, `source_models_from`, per-modality resolution; `resolve_llm(:slot)` merges `WritersRoom::Config` YAML + preset map.
- **`Directable`** (`lib/writers_room/directable.rb`) — prompt-control registry + `builder` + named presets (`:detective`, `:scientist`, `:mentor`, `:rebel`, `:comedian`); `Character#apply_directable_controls` and `#apply_directable_preset` rewrite the system prompt.
- **`Character#configured_model`** — explicit `llm_config.model` or archetype-tiered chain (protagonist/antagonist→primary, supporting→backup, minor→fallback).
- **Provider** — `RubyLLM.chat(model:)` everywhere; `source_models_from :openrouter` throughout the services.

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [supplemental-publishing](supplemental-publishing.md)
