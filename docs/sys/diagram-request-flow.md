---
type: report
name: diagram-request-flow
title: Diagram — Request & Playback Flow
description: Session creation, HLS streaming, beacon/section-change loop, and splice commit flow
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, diagram, playback, hls, splice]
---

# Request & Playback Flow

← [ARCHITECTURE](../ARCHITECTURE.md)

## Session creation & playback loop

```mermaid
sequenceDiagram
    participant UI as StageUI
    participant SC as SessionsController
    participant ST as StreamsController
    participant PJ as SegmentPumpJob
    participant SG as Segmenter
    participant PL as PlaylistComposer
    participant BC as BeaconsController
    participant BB as SessionBridge
    participant PB as PhaseBroadcaster
    participant DL as RecommendDealer

    UI->>SC: POST /trip/sessions, work take archetype spread or wall
    SC->>SC: resolve take, Session state live
    SC->>PJ: perform_later session.id + seq 0
    PJ->>SG: stale, call single-pass fMP4
    SG-->>PJ: Segment rows take + sequence
    PJ->>PJ: touch LRU, evict_stale, enforce_ceiling!

    UI->>ST: GET /sessions/:id/playlist.m3u8
    ST->>PL: compose session, virtual seq to take_id + actual_seq
    PL-->>UI: m3u8 with EXT-X-MAP per take, ENDLIST when last take ready
    loop media segments
        UI->>ST: GET /sessions/:id/seg/:seq.m4s?take_id&actual_seq
        ST->>ST: resolve path, touch last_used_at, send_file
    end

    UI->>BC: POST /sessions/:id/beacon playhead
    BC->>BC: ignore backward beacons unless seek
    alt section boundary crossed
        BC->>BC: record implicit hold or bail FeedbackEvent
        BC->>BB: on_section_change section + take
        BB->>BB: MusicalClock.tick_section! to TickBus musical
        BC->>PB: broadcast_if_changed
        BC->>DL: deal session, 4 slots
        BC-->>UI: refreshed deal + now panels, turbo or html
    end
```

## Splice commit flow

```mermaid
sequenceDiagram
    participant UI
    participant SP as SplicesController
    participant SCH as SpliceScheduler
    participant SEAM as Seam
    participant BRJ as BridgeRenderJob
    participant PJ as SegmentPumpJob
    participant BB as SessionBridge
    participant CR as CutRecorder

    UI->>SP: POST /sessions/:id/splices seam_id + quantize
    SP->>SCH: schedule session + seam + quantize
    SCH->>SCH: resolve_target, section or bar boundary vs playhead
    SCH->>SCH: CutEvent kind seam + splice_log push
    SCH->>SCH: session.current_take = seam.to_section.take
    SCH->>BRJ: perform_later seam.id
    SCH->>PJ: perform_later session.id + target segment
    SCH-->>SP: result ok + target
    SP->>BB: on_splice seam
    SP-->>UI: deal + past-events + cut-ribbon HTML

    note over UI,CR: On finalize, CutRibbon then Recorder builds ordered CutEvents then Cut EDL then CutsExportJob
```

## Cancel splice

`Scheduler#cancel` pops the last `splice_log` entry and restores `current_take_id` to `from_take_id` (`app/services/triptych/splice/scheduler.rb`). The playlist composer replays the log, so the next playlist request reflects the restored take.

## Key files

| Step | File |
|---|---|
| Session creation & stage | `app/controllers/triptych/sessions_controller.rb` |
| Playlist / init / segment serving | `app/controllers/triptych/streams_controller.rb` |
| Segment pump + LRU eviction | `app/jobs/triptych/segment_pump_job.rb` |
| Virtual→actual seq mapping | `app/services/triptych/playlist/composer.rb` |
| Beacon handling, implicit feedback | `app/controllers/triptych/beacons_controller.rb` |
| Splice scheduling/rollback | `app/services/triptych/splice/scheduler.rb` |
| Backbeat integration | `lib/backbeat/session_bridge.rb` |
| Recommendation slots | `app/services/triptych/recommend/dealer.rb` |

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [media pipeline](diagram-media-pipeline.md)
