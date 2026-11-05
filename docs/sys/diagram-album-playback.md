---
type: report
name: diagram-album-playback
title: Diagram — Album Playback & Variant Resolution
description: Album/track/variant data flow, VariantResolver fallback chain, flat playlist composition, and mid-playback variant switching
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, diagram, albums, variants, hls]
---

# Album Playback & Variant Resolution

← [ARCHITECTURE](../ARCHITECTURE.md)

## Model & resolution flow

```mermaid
graph TD
    ALB["Album<br/>slug · title · state live/archived"] --> TRK["AlbumTrack<br/>position · work · base_take"]
    ALB --> VAR["AlbumVariant<br/>key A/B/C · style_cohort · name"]
    TRK --> W[Work] --> TAKES["Take n"]
    VAR --> COH[StyleCohort] --> COVERS["cohort cover takes"]
subgraph "VariantResolver.resolve"
        R1{"1. ready cover in<br/>variant cohort?"} -->|yes| M["matched · cohort_cover"]
        R1 -->|no| R2{"2. base_take override<br/>ready?"}
        R2 -->|yes| F1["fallback · base_override"]
        R2 -->|no| R3{"3. first ready take<br/>for work?"}
        R3 -->|yes| F2["fallback · work_default"]
        R3 -->|no| R4{"4. previous take?"}
        R4 -->|yes| F3["fallback · previous_take"]
        R4 -->|no| X[missing]
    end
```

## Flat playlist composition

```mermaid
sequenceDiagram
    participant UI as AlbumStage
    participant AC as AlbumsController
    participant VR as VariantResolver
    participant ACB as AlbumComposer
    participant TRJ as TakeRenderJob
    participant ST as StreamsController

    UI->>AC: GET /trip/albums/:id/start, variant optional
    AC->>AC: ensure or reuse live album Session
    AC->>AC: set album + album_variant
    AC->>VR: resolve each track for variant
    VR-->>AC: Resolution matched / fallback / missing
    AC->>TRJ: perform_later take_id for pending takes

    UI->>AC: GET /trip/albums/:id/playlist.m3u8
    AC->>ACB: compose album + session
    ACB->>ACB: flat segment list
    ACB->>ACB: boundary when take_id changes OR actual_seq restarts
    ACB-->>UI: m3u8 with EXT-X-DISCONTINUITY + EXT-X-MAP init.mp4?take_id=N per take
    ACB-->>UI: ENDLIST when complete
    loop
        UI->>ST: GET seg/:seq.m4s?take_id&actual_seq
        ST-->>UI: media segment, same byte-serving as sessions
    end

    UI->>AC: POST /trip/albums/:id/switch_variant key + playhead
    AC->>AC: clamp resume offset vs current track timing
    AC->>AC: session.album_variant = new
    AC->>AC: append album_switch_log
    AC-->>UI: new playlist position, dual GainNode crossfade client-side
```

## Form editing

`Albums::FormApply.call` validates (title, track positions, overrides, ≤3 variants with distinct cohorts) **before** writing, then replaces tracks and updates variants inside `Album.transaction(requires_new: true)` — a savepoint so failures leave the live album untouched. `AlbumsController` exposes shelf/maker/stage plus a variant-resolution report view.

## Key files

| Concern | File |
|---|---|
| Controller | `app/controllers/triptych/albums_controller.rb` |
| Variant resolution | `app/services/triptych/albums/variant_resolver.rb` |
| Form validation/apply | `app/services/triptych/albums/form_apply.rb` |
| Flat playlist | `app/services/triptych/playlist/album_composer.rb` |
| Take rendering (session-free) | `app/jobs/triptych/take_render_job.rb` |
| Segment/init serving | `app/controllers/triptych/streams_controller.rb` |
| Schema | `db/migrate_triptych/20261012000001_create_triptych_albums.rb` |

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [supplemental-interfaces](supplemental-interfaces.md)
