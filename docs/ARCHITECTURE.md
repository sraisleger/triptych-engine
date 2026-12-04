---
type: report
name: triptych-architecture
title: Triptych Engine — System Architecture
description: Code-derived architecture hub for the triptych-engine gem — namespaces, interfaces, media pipeline, behavioral runtime, data model, and links to focused diagrams and deep dives
date: 2026-11-04
version: triptych 0.1.0
status: final
tags: [triptych, architecture, subtext, backbeat, writers-room, blish]
---

# Triptych Engine — System Architecture

A compositional media player for the VAMP studio platform. This gem packages **two Rails engines and three library runtimes** in one codebase:

- **`Triptych`** — the audio engine: HLS streaming, section-aware splicing, recommendations, cuts/exports, and album variants.
- **`WritersRoom`** — a narrative engine: LLM-driven scene direction, character psychology, memory, tarot/Dramatica/I Ching storyform tools.
- **`Subtext`** — a behavioral runtime: workspaces, agents, profile dimensions, clocks, tick bus, event store, representations.
- **`Backbeat`** — music-specific Subtext extensions: a MusicalClock, tempo/section/energy dimensions, and a `SessionBridge` into Triptych playback.
- **`Blish`** — a publishing layer: source registration, a port-based manifest import pipeline, and polymorphic `Publication` records.

> **Namespace assumptions.** Per project convention, Blish, Subtext, and WritersRoom are treated as **active, loaded namespaces** even though parts of the Rails autoload config skip them (`lib/triptych/engine.rb:13-18` ignores those paths for the *Rails* autoloader — the namespaces load through their own entry points). The `lib/` tree overall is **undergoing re-integration**; this document treats it as a first-class part of the engine, equal to `app/`.

## Overview

```mermaid
graph TD
subgraph "VAMP host app"
        MED[("MED catalog.db<br/>SQLite")]
        VERSE["Verse models<br/>Book / Leaf / Page"]
        MW["Musicwall::Wall"]
        ACCT["Account"]
    end
subgraph "triptych-engine gem"
subgraph "Rails engines"
            TE["Triptych::Engine<br/>/trip"]
            WRE["WritersRoom::Engine<br/>specs / scenes / characters"]
        end
subgraph "Triptych domain"
            CTRL["Controllers<br/>sessions · streams · splices<br/>beacons · albums · cuts"]
            SVC["Services<br/>Segmenter · Composer · Scheduler<br/>Dealer · Exporter · MedSync"]
            MDL["Models<br/>Work→Take→Section→Seam<br/>Session · Cut · Album"]
        end
subgraph "Runtimes"
            SUB["Subtext<br/>workspace/agent/profile<br/>clocks · TickBus · EventStore"]
            BB["Backbeat<br/>MusicalClock · dimensions<br/>SessionBridge"]
            BL["Blish<br/>Client · Listener/Importer<br/>Publication"]
            WR["WritersRoom libs<br/>SceneDirector · StoryArchitect<br/>SubtextBehaviorEngine · engines/*"]
        end
    end

    MED -->|MedSync read-only| SVC
    MED -->|TracksetResolver SQL| WR
    TE --> CTRL --> SVC --> MDL
    CTRL -->|on_splice + on_section_change| BB
    BB --> SUB
    WRE --> WR -->|SubtextBehaviorEngine| SUB
    MDL -->|BlishPublishable| BL
    BL -->|imports manifest| VERSE
    MW -.->|session wall| MDL
    ACCT -.->|belongs_to| WRE
```

## 1. Purpose

**Triptych** is a *compositional* player: instead of playing tracks end-to-end, it plays **sections** of **takes** of **works** and lets the listener splice across them at scored **seams**. Every listening session can be recorded as a **cut** (an EDL), exported to audio, and published. On top of the core player it provides:

- **Divination-informed curation** — tarot spreads map to pool queries that constrain the recommendation Dealer (`lib/triptych/divination/`).
- **Phase-driven sessions** — opening → rising_action → midpoint → climax → resolution phases weight the four recommendation slots (deepen/shift/change/wild).
- **Album playback** — ordered albums of works with A/B/C style-cohort variants, served as flat VOD playlists.
- **WritersRoom** — a parallel narrative stack where scenes are "directed" by LLMs and characters are backed by the same Subtext behavioral runtime the music side uses.

## 2. Interfaces

| Surface | Location | Mechanism |
|---|---|---|
| HTTP routes (Triptych) | `lib/triptych/engine.rb` routes block | `GET/POST/PATCH` under the engine mount (`/trip`) |
| HTTP routes (WritersRoom) | `config/routes.rb` | projects, specs, scenes, characters, drama tools |
| ActionCable | `Triptych::SessionChannel`, `writers_room:triptych:phase_changes` | session & phase broadcasts |
| Background jobs | `app/jobs/triptych/*` | segment pump, take render, section detect, seam matrix, bridge render, cuts export |
| Python analysis | `Triptych::Config` (`lib/triptych/config.rb`) | `section_detector.py`, `align.py` via `Open3` |
| ffmpeg | `Triptych::FfmpegHelper`, services | segmentation, bridges, stem mixing, export, waveforms |
| File ports | `ports/` under `Rails.root` | Blish import/export/archive/stash |
| Tick bus | `Subtext::TickBus` on `LocalBus` | `subtext.tick` topic, scale-filtered subscriptions |
| Event store | `subtext_events` table | event-sourced agent state |

See [supplemental-interfaces](sys/supplemental-interfaces.md) for the full endpoint/job/channel reference.

## 3. Execution flow

Two principal flows, both session-centric:

**Playback loop.** `SessionsController#create` resolves a take (work / archetype / spread / random / wall), queues `SegmentPumpJob`, and the Stage view beacons the playhead. `BeaconsController` detects section boundaries → implicit feedback → `Backbeat::SessionBridge.on_section_change` → `MusicalClock` tick → dimension updates → phase broadcast + re-dealt recommendations.

**Splice loop.** `SplicesController` → `Splice::Scheduler` resolves a quantized boundary (section/bar), records a `CutEvent` + `splice_log`, swaps `current_take`, queues `BridgeRenderJob` + `SegmentPumpJob`. `Playlist::Composer` rewrites the virtual HLS sequence space across the splice history so the client sees a continuous timeline.

See [diagram-request-flow](sys/diagram-request-flow.md).

## 4. Media pipeline

```text
MED catalog.db ──MedSync──▶ Work / Take / StyleCohort / Stem
        │
        ▼ (SectionDetectJob → section_detector.py)
Sections ──SeamMatrixBuildJob──▶ align.py + SeamScorer ──▶ Seam(relation, grade, bridge_strategy)
        │
        ▼ (SegmentPumpJob / TakeRenderJob → Segmenter)
HLS fMP4 segments + init.mp4 ──▶ StreamsController ──▶ hls.js
        │
        ▼ (CutRecorder → CutsExportJob → Exporter)
ffmpeg concat + loudnorm ──▶ FLAC/MP3/WAV + waveform ──▶ Blish publish
```

The **masters** path renders an entire take in a single ffmpeg pass (`render_masters_single_pass`, pipeline v2); stem modes keep a legacy per-window path. `Segment` rows are a managed cache — 2 GiB ceiling, stale + LRU eviction. See [diagram-media-pipeline](sys/diagram-media-pipeline.md) and [supplemental-media](sys/supplemental-media.md).

## 5. Namespace structure

| Namespace | Role | Root | Loads via |
|---|---|---|---|
| `Triptych` | Media engine | `app/{models,controllers,services,jobs,components}/triptych`, `lib/triptych` | `lib/triptych.rb` + `Triptych::Engine` |
| `WritersRoom` | Narrative engine | `app/*/writers_room`, `lib/writers_room` | `lib/writers_room.rb` + `WritersRoom::Engine` |
| `Subtext` | Behavioral runtime | `lib/subtext` | `lib/subtext.rb` (own Zeitwerk loader; `Subtext.boot!`) |
| `Backbeat` | Musical Subtext layer | `lib/backbeat` | `lib/backbeat.rb`, required from engine `after_initialize` |
| `Blish` | Publishing | `lib/blish`, `app/models/blish` | `lib/blish.rb` (explicit requires) |

Cross-boundary calls worth noting: `Divination::Dealer` instantiates `WritersRoom::Engines::Tarot::SpreadEngine` (`lib/triptych/divination/dealer.rb:137`); `BeaconsController`/`SplicesController` call `Backbeat::SessionBridge`; `WritersRoom::SceneDirector` reads a Triptych manifest for variation switching. See [diagram-namespace-structure](sys/diagram-namespace-structure.md).

## 6. Behavioral runtime

`Subtext::Agent` (a `Guise::Actor`) carries a `Profile` of named `BaseDimension`s. Clocks publish ticks through `TickBus`; `TickHandler` fans each tick into `CollectiveEnvironment` (region-averaged state vectors) and `ContextualBehaviorEngine`, then appends to `EventStore`. `Representable` gives agents `agent >> :representation` proxies.

**Backbeat** is the musical specialization: `SessionBridge` builds one agent per listening session with `TempoDimension`, `SectionDimension`, `EnergyDimension`, and three representations (`Performance`, `Listener`, `Curator`) that can rank takes, evaluate seams, and gate splice suggestions.

See [diagram-behavioral-runtime](sys/diagram-behavioral-runtime.md) and [supplemental-narrative](sys/supplemental-narrative.md).

## 7. Data model

Three migration streams share the host DB:

- **`db/migrate_triptych/`** — `triptych_*` tables (catalog, sessions, cuts, albums, spreads, readings).
- **`db/migrate/`** — `writers_room_*` tables (projects, characters, scenes, memories…), `blish_publications`, `subtext_events`.
- Host tables Blish operates on (`books`, `leaves`, …) live in the VAMP app, not here.

Core spine: `Work 1—n Take 1—n Section`, `Section n—n Seam`, `Take 1—n Segment`; `Session → Cut → CutEvent`; `Album → AlbumTrack / AlbumVariant`; `Spread → SpreadCard`. See [diagram-schema-erd](sys/diagram-schema-erd.md).

## 8. Album playback

`AlbumsController` reuses the ordinary stream endpoints: `AlbumComposer` resolves each track via `VariantResolver` (cohort cover → base override → any ready take → previous take) and emits a single flat playlist with `#EXT-X-DISCONTINUITY` + `#EXT-X-MAP?take_id=N` at boundaries; `switch_variant` clamps the resume offset and logs the switch. `TakeRenderJob` renders newly-resolved takes independent of any session. See [diagram-album-playback](sys/diagram-album-playback.md).

## 9. Publishing

A `Cut` includes `Triptych::BlishPublishable` → writes `edl.md` + `manifest.md` under `ports/import/triptych-cut-<id>` and records a `Blish::Publication`. `Blish::Listener` scans ports, `ManifestParser` builds a tree, `Importer` materializes `Book`/`Leaf` content via `Blish::Client` against host (Verse) models, then archives or stashes the package. WritersRoom `Scene`s publish through the `Client` directly. See [supplemental-publishing](sys/supplemental-publishing.md).

## 10. Caveats & known seams

- **Dual route files** — Triptych routes live inline in `lib/triptych/engine.rb`; `config/triptych_routes.rb` is a shadow file no loader references. `config/routes.rb` is the WritersRoom engine's route set.
- **Coupling** — `Divination::Dealer` → `WritersRoom` (punchlist P2-2); `SessionBridge` → `Musicwall::Wall` association is optional.
- **Blish host dependency** — `Blish::Client` calls `Book`/`Leaf`/`Page`/`Section`/`Picture` and `leaf_search_index`, which are VAMP host models, not this gem's. **Confirmed absent in VAMP (2026-12-03):** no `Book`/`Leaf`/`Page`/`Section`/`Picture` models exist in the host app, so `Blish::Client` book/leaf operations and `Blish::Importer` raise NameError in practice. Only the file-drop half of the pipeline works here (write `ports/import/<slug>/manifest.md` + a `Blish::Publication` row), which is what `Triptych::BlishPublishable` does. Do not build on `Blish::Client` until a host Verse exists.
- **Splice pump ordering** — `Splice::Scheduler` enqueues `SegmentPumpJob` with `target[:segment]` (a segment index on the *new* take); the pump then renders `session.current_take`, so ordering is correct but the argument means "pump from this sequence onward."
- **Stale docs** — `docs/` predates Backbeat wiring and enum changes (e.g. `Seam::RELATIONS`, `GRADES`, `BRIDGE_STRATEGIES`). This document treats code as truth.

### Load topology of the vendored namespaces (verified 2026-12-03)

The sibling namespaces `lib/writers_room`, `lib/blish`, `lib/backbeat`, `lib/subtext` load through a deliberately non-standard topology. **The hand-ordered `require_relative` chains are load-bearing — do not reorder or Zeitwerk-ify them** (they were tuned against autoloader conflicts in TAP-003/TAP-006):

1. `lib/triptych/engine.rb` requires `lib/subtext.rb` at file scope. Its `triptych.autoload_ignore` initializer tells the **Rails** autoloader to ignore `lib/{subtext,backbeat,blish}` (they manage themselves). `config.after_initialize` requires `lib/backbeat.rb` — this ordering matters because Backbeat hand-requires a *subset* of Subtext files in dependency order. An initializer registers Blish source `:triptych`.
2. `lib/writers_room.rb` boots its own Zeitwerk loader (`Zeitwerk::Loader.for_gem`) that ignores the sibling namespaces plus `llm_kit`/`directable` (both load via explicit requires because they define top-level/non-matching constants: `LLMKit`, `WR`). It then requires `subtext` and `blish` directly, and `WritersRoom::Engine` registers Blish source `:writers_room` and calls `Subtext.boot!` in an initializer.
3. `Triptych::Narrative = ::WritersRoom` (`lib/triptych/narrative.rb`) is an alias, not a copy — there is exactly one writers_room implementation. WritersRoom's controllers/views/models live in *this gem's* `app/` tree and are served through Triptych::Engine's inline routes at `/trip/narrative` (the `namespace :drama` routes were removed 2026-12-03 — they had no controllers; Dramatica remains reachable via code/tests).
4. `Subtext::TickBus` wraps `LocalBus` in-process pub/sub; clocks (`SystemClock`, `PhaseClock`, Backbeat's `MusicalClock`) register in `Subtext::Clocks::ClockRegistry` and publish ticks that dimensions/representations subscribe to. No external broker.

## Doc index

| Document | Question it answers |
|---|---|
| [diagram-namespace-structure](sys/diagram-namespace-structure.md) | What modules exist and who loads whom? |
| [diagram-request-flow](sys/diagram-request-flow.md) | How does a playback session and splice work end-to-end? |
| [diagram-media-pipeline](sys/diagram-media-pipeline.md) | How does audio get from MED to HLS to export? |
| [diagram-schema-erd](sys/diagram-schema-erd.md) | What is the database schema? |
| [diagram-behavioral-runtime](sys/diagram-behavioral-runtime.md) | How do Subtext and Backbeat drive behavior? |
| [diagram-album-playback](sys/diagram-album-playback.md) | How do albums, variants, and the flat playlist work? |
| [supplemental-interfaces](sys/supplemental-interfaces.md) | Full routes, jobs, channels, config reference |
| [supplemental-media](sys/supplemental-media.md) | Segmenter, composer, scheduler, renderer, exporter internals |
| [supplemental-narrative](sys/supplemental-narrative.md) | WritersRoom, Subtext, Backbeat, divination internals |
| [supplemental-publishing](sys/supplemental-publishing.md) | Blish ports, manifests, client, publication lifecycle |

*Derived from source code at triptych 0.1.0, 2026-11-04. `prj/`, `scripts/`, `vendor/`, `data/` excluded by request.*
