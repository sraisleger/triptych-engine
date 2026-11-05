---
type: report
name: supplemental-interfaces
title: Supplemental — Interfaces (Routes, Jobs, Channels, Config)
description: Complete route map, controller actions, background jobs, ActionCable channels, and configuration surface
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, supplemental, routes, jobs, channels]
---

# Supplemental — Interfaces

← [ARCHITECTURE](../ARCHITECTURE.md)

## Triptych routes (`lib/triptych/engine.rb` routes block; mounted at `/trip`)

| Method | Path | Controller#action | Purpose |
|---|---|---|---|
| GET | `/` | `catalog#index` | Stage dashboard |
| GET | `/catalog` | `catalog#index` | Catalog report view |
| GET | `/readings` | `readings#index` | Song readings |
| POST | `/sessions` | `sessions#create` | Start session (work/take/archetype/spread/wall/random/style) |
| GET | `/sessions/:id` | `sessions#show` | Stage view |
| GET | `/sessions/:id/studio` | `sessions#studio` | Style Studio surface |
| POST | `/sessions/:id/style` | `sessions#switch_style` | Switch take same-work |
| POST | `/sessions/:id/beacon` | `beacons#create` | Playhead/section updates |
| POST | `/sessions/:id/splice` | `splices#create` | Commit splice |
| POST | `/sessions/:id/unsplice` | `splices#destroy` | Rollback last splice |
| POST | `/sessions/:id/finalize` | `cuts#create` | Cut → record + export |
| GET | `/sessions/:id/deal` | `deals#index` | Recommendation candidates |
| GET | `/sessions/:id/playlist.m3u8` | `streams#playlist` | Virtualized HLS playlist |
| GET | `/sessions/:id/init.mp4` | `streams#init` | fMP4 init segment |
| GET | `/sessions/:id/seg/:sequence.m4s` | `streams#segment` | Media segment w/ `take_id`/`actual_seq` |
| GET | `/sessions/:id/mixer` | `mixers#show` | Mixer UI |
| POST | `/sessions/:id/mixer` | `mixers#update` | Apply gains → StemMixer |
| GET | `/spreads/current` | `spreads#current` | Active spread |
| POST | `/spreads/offer` | `spreads#offer` | Offer card slots |
| POST | `/spreads` | `spreads#create` | Draw + persist spread |
| GET | `/spreads/:id` | `spreads#show` | Spread detail + phase cards |
| GET | `/seams/:id/audition` | `auditions#show` | 4s normalized seam preview |
| GET | `/cuts` | `cuts#index` | Cut list |
| GET | `/cuts/:id` | `cuts#show` | Cut detail |
| POST | `/cuts/:id/fork` | `cuts#fork` | Clone cut + events |
| POST | `/cuts/:id/publish` | `cuts#publish` | BlishPublishable manifest → ports |
| GET | `/albums` | `albums#index` | Shelf |
| GET | `/albums/:id` | `albums#show` | AlbumStage player |
| GET/POST | `/albums/…` | `albums#*` | edit/form_apply/start/playlist/switch_variant |
| GET | `/ops/takes`, `/ops/seams` | `ops/*#index/show` | Ops dashboards |

> `config/triptych_routes.rb` is an unreferenced shadow of this set; `config/routes.rb` carries the WritersRoom engine's routes instead.

## WritersRoom routes (`config/routes.rb`)

`projects` (with `activity`, `board`, `cast`, `structure`, `publications` member views) → `characters`, `scenes` (`scene_replays`, `scene_exports`, `scene_reviews`, `directions`), `story_specs` + `chat`/`generate` actions, `stages`/`scene_stages`, `psyches`, `dashboard#index`, Dramatica storyform tools.

## Controllers (purpose map)

| Controller | Role |
|---|---|
| `SessionsController` | Session create/show/studio; take resolution paths; segment pump enqueue |
| `StreamsController` | Playlist, init, and segment byte-serving incl. multi-take mapping |
| `BeaconsController` | Monotonic playhead, implicit hold/bail feedback, Backbeat + phase broadcast, panel refresh |
| `SplicesController` | Schedule/cancel splices, Backbeat `on_splice`, refresh panels |
| `DealsController` | `Recommend::Dealer` candidates for a session |
| `SpreadsController` | Card offer/draw/show; Turbo Stream + JSON |
| `CutsController` | List/show/finalize/export/download/fork/publish |
| `AlbumsController` | Shelf/maker/stage, FormApply, playlist, switch_variant |
| `MixersController` | Persist `mixer_state`, invoke `StemMixer` |
| `AuditionsController` | Ensure bridge render, produce normalized 4s audition |
| `ReadingsController` | `SongReading` listing with works |
| `CatalogController` | `CatalogReport` dashboard |
| `Ops::Takes/Seams` | Read-only ops surfaces (Phlex) |

## Jobs (`app/jobs/`)

| Job | Input | Delegates to |
|---|---|---|
| `SegmentPumpJob` | session_id, from_sequence | `Segmenter` on `session.current_take`; 3-segment lookahead; LRU + ceiling |
| `TakeRenderJob` | take_id, from_sequence | `Segmenter` (session-free album rendering) |
| `SectionDetectJob` | take_id / batch + limit | `Analysis::SectionDetector` |
| `SeamMatrixBuildJob` | limit, relation | `Analysis::SeamMatrixBuilder` |
| `BridgeRenderJob` | seam_id | `Render::BridgeRenderer` |
| `CutsExportJob` | cut_id, format | `Cuts::Exporter` |
| `WritersRoom::SceneExecutionJob` | scene_id | `SceneDirector#execute` |
| `WritersRoom::StorySpecOpeningJob` | spec_id | `StoryArchitect#open_session` |

## Channels

| Channel | Stream | Producer |
|---|---|---|
| `Triptych::SessionChannel` | per-session stream | phase broadcasts, panel refresh hints |
| `writers_room:triptych:phase_changes` | global | `PhaseBroadcaster` (WR-facing) |
| `SceneExecutionChannel` (WR) | per-scene | scene progress, narrative events, phase+variation switches |

## Configuration

| Surface | File | Env keys |
|---|---|---|
| MED DB / python scripts / outputs / transient maps | `lib/triptych/config.rb` | `TRIPTYCH_MED_DB`, `TRIPTYCH_PYTHON`, `TRIPTYCH_OUTPUT_DIR`, `TRIPTYCH_SECTION_MAP_DIR`, `TRIPTYCH_ALIGNMENT_DIR` |
| WritersRoom provider/model + defaults | `lib/writers_room/config.rb` | `WR_*` (yaml-backed) |
| Blish ports/source/defaults | `lib/blish/configuration.rb` | — |
| Directable controls/presets | `lib/writers_room/directable.rb` | — |
| Importmap (hls.js vendored) | `config/importmap.rb` | — |
| Migrations path | `db/migrate`, `db/migrate_triptych` | — |

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [supplemental-media](supplemental-media.md)
