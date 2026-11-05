---
type: report
name: prj-review-fractal-almanac-lyric-studio
title: Review — prj/fractal-almanac + prj/lyric_studio
description: Inventory and integration assessment for two prj libraries targeting Triptych/WritersRoom divination and lyric-editing features
date: 2026-11-05
version: triptych 0.1.0
tags: [review, divination, timewave, lyric-studio, integration, inventory]
status: draft-review
---

# Review — `prj/fractal-almanac` + `prj/lyric_studio`

**Date:** 2026-11-05 · **Engine:** triptych-engine 0.1.0

## Contents

- [Part 1: Fractal Almanac](#part-1-fractal-almanac)
  - [What it is](#11-what-it-is)
  - [Inventory](#12-inventory)
  - [What works vs. what is facade](#13-what-works-vs-what-is-facade)
  - [Existing in-engine overlap](#14-existing-in-engine-overlap)
  - [Integration candidates](#15-integration-candidates)
- [Part 2: lyric_studio](#part-2-lyric_studio)
  - [What it is](#21-what-it-is)
  - [Inventory](#22-inventory)
  - [Missing dependencies](#23-missing-dependencies)
  - [Integration options](#24-integration-options)
- [Part 3: Recommendation seeds](#part-3-recommendation-seeds)
- [Appendix A: File tables](#appendix-a-file-tables)

---

# Part 1: Fractal Almanac

## 1.1 What it is

A self-contained **React 19 + Vite + `@google/genai`** single-page app — an "AI Studio" (aistudio) export, not a library. The README points at `ai.studio/apps/drive/…`. It is essentially a skinned fork of the "Infinite Wiki" demo (`metadata-1.json` still describes the encyclopedia app; `SearchBar.tsx` is a deprecated stub from it).

**Core concept:** a 64³ coordinate space (`l`, `m`, `s` ∈ 1–64) navigable like a wiki-of-fate. Every coordinate streams an LLM-generated "almanac entry" and an LLM-generated SVG glyph. A canvas chart draws a Timewave waveform over a configurable date range; clicking a date or a word re-seats the coordinate.

## 1.2 Inventory

| File | Role | Weight |
|---|---|---|
| `services/timewave.ts` | **The real asset.** Deterministic Timewave generator: King Wen first-order differences → 6× expand → optional half-twist → `fractalize` (repeated append-reverse×scale, 12 levels) → ~1.57M-point wave. Date↔coordinate mapping via modulo cycle (default zero = 2012-12-21, ~164yr cycle). | 268 LOC |
| `services/geminiService.ts` | Prompt construction + streaming text + SVG generation via Gemini (text: `gemini-2.5-flash-lite`, visual: `gemini-2.5-flash`). Contains the 64-entry `getCoordinateConcept` name table and the dual "modern kernel" / "classical sage" prompt voices. | 173 LOC |
| `App.tsx` | State machine: coords, stream buffer, theme mode (`modern`/`classical`), chart range, zero-date settings modal. Word-click → hash → new coordinate. | 291 LOC |
| `components/TimewaveChart.tsx` | Canvas waveform, hover date readout, click-to-jump. | 154 LOC |
| `components/AlmanacNav.tsx` | L/M/S numeric inputs + date-jump + density toggle + random/next-tick. | 136 LOC |
| `components/ContentDisplay.tsx` | Streaming cursor display → post-stream interactive tokenization (stop-word filtered, every word is a link). | 97 LOC |
| `components/AsciiArtDisplay.tsx` | `dangerouslySetInnerHTML` SVG host + "FIG 1.0" caption. | 41 LOC |
| `components/LoadingSkeleton.tsx`, `index.css`, `index.html`, `index.tsx` | Boilerplate/shell. | — |
| `components/SearchBar.tsx` | **Dead** — deprecated null-render stub. | 12 LOC |

## 1.3 What works vs. what is facade

**Actually functional (deterministic, verifiable):**

- **`timewave.ts` in full.** King Wen first-order-difference seed, expand384, omniwave half-twist, three seed variants (`original`/`kelley`/`sheliak`), level-12 fractalization. The date→coordinate mapping with modulo-cycle wraparound is real arithmetic, not window dressing. This is the entire *value* of the app — everything else is presentation.
- **Chart rendering** — the canvas draw + mouse→date interpolation is complete.
- **Word→coordinate hashing** — deterministic per-word coordinate derivation (three seeds), a genuinely portable "any text → almanac coordinate" mechanism.
- **Tick navigation** (`l/m/s` rollover at 64) — the coordinate algebra is correct.

**Facade / thin / cosmetic:**

- **All generated content.** Entries and SVGs are unconstrained Gemini output keyed off prompt text — there is no stored almanac, no persistence, no real "content" behind a coordinate. Two calls to the same coordinate produce different text. `highDensity` toggle is sent to the prompt but the prompt doesn't actually branch on it — it's nearly a no-op parameter.
- **`getCoordinateConcept`** — a 64-name lookup that is *not* the canonical King Wen names; it's a paraphrased list (e.g., index 0 = 'Force' which is hexagram 1, but ordering doesn't match `KING_WEN` in timewave.ts). Worth noting for port-fidelity: the TS `KING_WEN` table feeds the wave; the concepts table feeds the prose. They are independent.
- **`SearchBar.tsx`** — vestigial from the Infinite Wiki template.
- **Trend detection** — compares `wave[i]` vs `wave[i+10]`; direction only, magnitude unused.
- **`.env.local`** — 35 bytes, presumably a Gemini key; **do not commit/copy into the engine.**

**Dead ends for porting:** React shell, Vite config, Gemini service — all supplanted by the engine's own stack (Phlex + SavvyOpenrouter/LLMKit + importmap).

## 1.4 Existing in-engine overlap

The engine already owns a divination suite at `lib/writers_room/engines/divination/`:

| Module | Contents | Relevant surface |
|---|---|---|
| `WaveformData` (`timewave_data.rb`) | The **canonical McKenna Timewave Zero**: 384-row `DATASET` + 384-point `WAVE_POINTS`, `powers` (64^i), `value_on_day` (fractal superposition loop), `value_for_date`, `score_for_date`. | **Same domain, different algorithm** — this is the authentic exponential-power series implementation; fractal-almanac's is a simplified recursive fractalization. |
| `IChingData` | 64-hexagram dictionary (`signature`, `seq`, `name`, trigrams) | Canonical hexagram names/signatures — the missing counterpart to the almanac's ad-hoc `getCoordinateConcept`. |
| `HexagramMapping` | year/date/index → hexagram; `timewave_to_hexagram_series`; `novelty_hexagram_for_date` | **Stale call site:** references `TimewaveData.novelty_for_date` and bare `TimewaveData` — neither exists; the file was authored against a `timewave_data.rb` that defined `TimewaveData`, which was since renamed `WaveformData`. Both `cosmological_clock.rb:70` and `hexagram_mapping.rb:54,56` will `NameError` if invoked. |
| `CycleData` | astronomical/calendrical constants, `SCALES` (macro/moderate/micro), astrological ages, element traditions | Feeds `CosmologicalClock`. |
| `HistoryData` | year → event list | Feeds `historical_resonance`. |
| `CosmologicalClock` | Subtext-compatible clock emitting macro/moderate/micro context each tick; `full_reading` | **The natural consumer/aggregator** — it's the "almanac" service in embryo, with the same broken `novelty_for_date` call. |
| `Triptych::Divination::{Dealer,AxisMapper,TracksetResolver}` (`lib/triptych/divination/`) | Tarot spread → music-pool constraints → trackset; `Dealer` defaults its spread engine to `WritersRoom::Engines::Tarot::SpreadEngine` | This is the live divination path in the app today (`SpreadsController`). |

**Naming note:** file is `timewave_data.rb`, module is `WaveformData`, callers say `TimewaveData`. Zeitwerk autoload resolves `WaveformData` from filename `timewave_data.rb` **incorrectly** — Zeitwerk expects `waveform_data.rb` for `WaveformData` (it may work if the loader maps it, but the caller-name/file-name/module-name trio is currently inconsistent). This is a latent load-time bug, independent of anything we port.

## 1.5 Integration candidates

Ordered by effort:

1. **Port `timewave.ts` → `WritersRoom::Engines::Divination::FractalWave` (~150 LOC Ruby).** Pure functions, no I/O. Keep `WaveformData` (McKenna-canonical) as one *variant*; add the almanac's generator (seed types + half-twist + levels/scale config) as a second, parameterized variant — `WaveformData` is fixed-data, `FractalWave` is generative. `date_to_coordinate` + `wave_for_range` carry over 1:1. Fixes nothing in the existing code but gives the engine both flavors.
2. **Repair the existing seam while you're in there:** either add `WaveformData.novelty_for_date` / a `TimewaveData` alias, or update `hexagram_mapping.rb` + `cosmological_clock.rb` to call `value_for_date`/`score_for_date`. Cheap, unblocks `CosmologicalClock#full_reading`.
3. **Coordinate-space navigation as a first-class concept.** `AlmanacCoordinate {l,m,s}` + `date_to_coordinate` + `coordinate_to_tick` is a clean, serializable address for a "moment" — maps naturally onto `Triptych::Session`/spread position, and onto `Subtext` tick context. Candidate home: `WritersRoom::Engines::Divination::AlmanacCoordinate` (value object) or `Triptych::Divination`.
4. **The 64³ concept-key.** Replace `getCoordinateConcept` with `IChingData` lookups (canonical names already present); keep the almanac's list only if the user wants the modern-kernel flavor. The `l` index → hexagram is already the semantics of `HexagramMapping.hexagram_for_timewave_index`.
5. **Word-hash → coordinate.** The `handleWordClick` hash is 10 lines of pure math; port as a `word_to_coordinate` helper to let any narrative token resolve to an almanac entry — fits the "every word is a link" interaction already present in `ContentDisplay`.
6. **Dual-voice prompts.** The modern/classical `system_instruction` pair maps directly onto the `Directable` preset/control pattern (`writers_room.controls.yml`, `Directable::PromptBuilder`). Best expressed as two `Directable::Control` presets rather than a new service.
7. **Waveform chart → Phlex + canvas.** `getWaveDataForRange` is trivially served as JSON (`/divination/wave?from&to`); the 100-line canvas draw ports to a small Stimulus controller. Optional — only needed if the almanac gets a UI.
8. **Do not port:** React app shell, Gemini client, `SearchBar`, CSS.

**Proposed landing zone:** `lib/writers_room/engines/divination/fractal_wave.rb` (generator) + `lib/writers_room/engines/divination/almanac.rb` (coordinate↔date↔hexagram↔novelty façade over `WaveformData`, `FractalWave`, `IChingData`, `HexagramMapping`). `CosmologicalClock` already consumes this namespace; a `Triptych::Divination` hook into `Dealer` (e.g., an almanac seed as an alternative to a tarot anchor) is a follow-on, not a prerequisite.

---

# Part 2: lyric_studio

## 2.1 What it is

A **partial port of a Gemini lyric-writing app** into VAMP idioms: Phlex components, `LLMKit` DSL, host `Obj`/`Conx` STI models, `SavvyOpenrouter` client. It is *not* runnable here — it was clearly lifted out of a `studio`/`lyricstudio` host context. Per `docs/VAMP_APP_CONTEXT.md`, a `lyricstudio` engine historically mounted at `/studio/lyrics` with an isolated `lyricstudio.sqlite3` DB — these files are its remnants.

## 2.2 Inventory

| File | Kind | Contents |
|---|---|---|
| `entry.rb` | AR model | `LyricStudio::Entry < Obj` — document root; `has_many :lines` via `parent_id` + `type` scoping |
| `line.rb` | AR model | `LyricStudio::Line < Obj` — one lyric line; `belongs_to :entry`, `has_many :words` |
| `word.rb` | AR model | `LyricStudio::Word < Obj` — token; `belongs_to :line` |
| `relationship.rb` | AR model | `LyricStudio::Relationship < Conx` — typed edge (rhyme/consistency links per the revision-mode legend) |
| `ai_service.rb` | Service | `LyricStudio::AIService` — `include LLMKit::Configurable`, `primary_llm :lyrics`, fallback `anthropic/claude-sonnet-4.5`. Three ops: `suggest_words` (synonym/blank-fill, JSON), `analyze_structure` (syllable count + rhyme letter + cross-line relationship extraction, JSON), `fill_blanks` (full text rewrite). Raw `SavvyOpenrouter::Client` call inside private `chat_completion`. |
| `ai_controller.rb` | Controller | `LyricStudio::AIController` — JSON endpoints `analyze`, `suggest`, `fill` |
| `pages_controller.rb` | Controller | `LyricStudio::PagesController#show` → renders `UI::Views::PageView` |
| `ui/views/page_view.rb` | Phlex view | Shell: wraps `Studio::Layouts::ApplicationLayout`, mounts `data-controller="lyric-studio"` |
| `ui/components/header.rb` | Phlex | Title bar, Writing/Revision mode toggle, Auto-Assist + Export buttons |
| `ui/components/workspace.rb` | Phlex | Container rendering both modes |
| `ui/components/writing_mode.rb` | Phlex | Big serif textarea editor + word/line stats strip ("Real-time Sync Active") |
| `ui/components/revision_mode.rb` | Phlex | Line-by-line revision view + rhyme/consistency legend + floating toolbar |
| `ui/components/sidebar.rb` | Phlex | "Linked Entities" list + static "Cascade Impact" bar |

## 2.3 Missing dependencies

Confirmed **not present** in this repo — all must come from VAMP (or be stubbed):

| Dependency | Referenced in | Status |
|---|---|---|
| `Obj` (host STI, `objs` table) | `entry.rb`, `line.rb`, `word.rb` | Host model — `docs/VAMP_APP_CONTEXT.md` §2 |
| `Conx` (host STI, `conxs` table) | `relationship.rb` | Host model |
| `ApplicationController` | `ai_controller.rb`, `pages_controller.rb` | Host controller — engine should use `WritersRoom::ApplicationController`/`Triptych::ApplicationController` |
| `Studio::Layouts::ApplicationLayout` | `page_view.rb` | **Studio engine layout** — host engine, not available |
| `lyric-studio` Stimulus controller | `page_view.rb` (`data-controller`), all components (`data_action`, `data_lyric_studio_target`) | **The entire JS is missing** — no `*.js` file anywhere. All interactivity (mode switching, `handleInput`, `setMode`, `autoAssist`, targets `editor`/`linesContainer`/`toolbar`/`relationshipsList`/`sidebar`/`stats`/`writing`/`revision`) is unwired. The Phlex is a static shell without it. |
| `SavvyOpenrouter::Client` | `ai_service.rb:68` | Not in this Gemfile; skills exist for it. `LLMKit` here uses `RubyLLM`/OpenRouter via `ModelResolver` — interface differs. |
| `LLMKit::Configurable` | `ai_service.rb:3` | Local `LLMKit` is a module (`include LLMKit`), **not** a `::Configurable` submodule — the include line is incompatible with `lib/writers_room/llm_kit.rb`. Minor rename on port. |
| Routes | — | No route file at all |
| Migrations | — | None needed if using host `objs`/`conxs`; needed only if re-isolating |
| `primary_llm :lyrics` preset | `ai_service.rb:5` | `:lyrics` alias undefined — `LLMKit::PresetResolver`/model alias config required |

## 2.4 Integration options

**Option A — Service-only harvest (smallest useful increment).** Take just `ai_service.rb` → `app/services/writers_room/lyrics/ai_service.rb` (or `WritersRoom::Lyrics::AIService` in `lib/`). Retarget `include LLMKit` (drop `::Configurable`), swap `SavvyOpenrouter::Client` for the engine's existing `resolve_llm` + `RubyLLM` path (pattern already in `WritersRoom::{SceneDirector,StoryArchitect}`), define a `:lyrics` preset. Get: structure analysis, word suggestion, blank-fill — usable by `SceneDirector`/a lyric endpoint with zero UI commitment.

**Option B — Full slice under WritersRoom (the stated direction).** Port models + service + Phlex UI + a `lyric_studio_controller.js` (rebuild the Stimulus controller — it's gone either way) into `WritersRoom` as a "lyricist workspace" surface:

- `LyricStudio::{Entry,Line,Word,Relationship}` can **stay on `Obj`/`Conx`** if mounted in VAMP — zero migrations, consistent with `studio` precedent. Inside the engine repo alone, they'd need local `Obj`/`Conx` stand-ins or a host-contract guard.
- Controllers hang off `WritersRoom::ApplicationController`; routes nest under `projects/:id` (an `Entry` per scene/project) or as a top-level `resources :lyrics`.
- Phlex → `app/components/writers_room/lyrics/*`; layout swap to the WritersRoom layout instead of `Studio::Layouts`.
- `Relationship < Conx` is the strongest single idea in the port — typed word↔word edges (rhyme, character-name consistency, dependency) are exactly the substrate an agentic lyric editor needs, and it dovetails with the Sidebar "Linked Entities" + revision-mode color legend already stubbed in the components.

**Option C — `Triptych` namespace instead.** If the lyric surface is to *consume* session/spread context (lyrics generated from a narrative reading, sung against a mix), `Triptych::Lyrics::*` under `lib/triptych/` + `app/` puts it next to `Sessions`/`Spreads` and `Backbeat`. More coupling to playback; less to WritersRoom editing idioms.

**Recommended:** Option A now (port the service, define the preset, write one test against `analyze_structure`/`fill_blanks`), Option B next once the integration proposal lands. Option C only if the lyric surface is primarily a playback-time artifact.

**Watch-outs:**

- `Relationship` has no methods — the *type* field is the schema; the JS was presumably carrying the logic. `analyze_structure` returns `relationships` entries (`type`, `word_text`, `line_indices`) designed to *persist* as `Relationship` rows — that write path is absent.
- `Entry`/`Line`/`Word` `default_scope`s all filter on `type` — standard STI pattern; fine on host `Obj`.
- `pages_controller.rb` renders `layout: false` — the PageView is self-contained incl. layout render; keep or drop per Option B/C layout choice.

---

# Part 3: Recommendation seeds

For the follow-up spec, the clean pair of moves is:

1. **Fractal Almanac → `WritersRoom::Engines::Divination`**: port the wave generator + coordinate mapping as pure-Ruby modules (no external deps), wire the broken `novelty_for_date` seam while in there, and let `CosmologicalClock`/`HexagramMapping` become the façade. The "two voices" belong in `Directable` presets. UI is optional and last.
2. **lyric_studio → `WritersRoom::Lyrics`** (service-first, then full slice): models stay `Obj`/`Conx`-backed for VAMP; service retargeted to local `LLMKit` + `RubyLLM`; Phlex components carry over nearly verbatim but need a **from-scratch `lyric-studio` Stimulus controller** — the single biggest gap; and `Studio::Layouts::ApplicationLayout` must be replaced by the WritersRoom layout.

Both share one theme: **the durable assets are pure-data/pure-function cores** (timewave math, coordinate algebra, lyric-structure JSON contracts, `Conx` relationship schema). The shells around them are throwaway and should not be ported.

---

# Appendix A: File tables

**fractal-almanac** (13 files + `.env.local`)

```
App.tsx                    291 LOC  state shell, settings modal, chart section
index.tsx / index.html / index.css   vite entry + stylesheet
package.json / tsconfig.json / vite.config.ts / metadata*.json
components/ AlmanacNav 136 · TimewaveChart 154 · ContentDisplay 97
            AsciiArtDisplay 41 · LoadingSkeleton 26 · SearchBar 12(dead)
services/   timewave.ts 268 (port target) · geminiService.ts 173 (prompts)
```

**lyric_studio** (13 files)

```
entry.rb · line.rb · word.rb      Obj STI models (entry→lines→words)
relationship.rb                   Conx STI edge (untyped, schema-free)
ai_service.rb  77 LOC             LLMKit service (port target)
ai_controller.rb · pages_controller.rb
ui/views/page_view.rb             Phlex shell → Studio layout (missing)
ui/components/ header 51 · sidebar 30 · workspace 17
              writing_mode 39 · revision_mode 42
```

**Missing:** `lyric-studio` Stimulus controller (all JS), routes, `Obj`/`Conx`/`ApplicationController`/`Studio::Layouts` host deps, `:lyrics` LLM preset, `SavvyOpenrouter` wiring.
