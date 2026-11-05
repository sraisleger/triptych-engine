---
type: report
name: diagram-media-pipeline
title: Diagram — Media Pipeline (MED → Analysis → HLS → Cut/Export)
description: Ingest, analysis, seam scoring, segmentation, playlist composition, and cut export pipeline
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, diagram, media, ffmpeg, hls, edl]
---

# Media Pipeline

← [ARCHITECTURE](../ARCHITECTURE.md)

## End-to-end pipeline

```mermaid
flowchart LR
subgraph "External"
        MEDDB[("MED catalog.db<br/>entries + lineage")]
        PY1[section_detector.py]
        PY2[align.py]
        FFMPEG[ffmpeg binary]
    end
subgraph "Ingest"
        MS["Ingest::MedSync<br/>read-only sync"]
    end
subgraph "Catalog AR"
        W[Work] --> T[Take] --> ST[Stem]
        T --> SC[Section]
        T --> SG[Segment]
        SC --> SEAM[Seam]
        T --> COH[StyleCohort]
    end
subgraph "Analysis jobs"
        SDJ[SectionDetectJob]
        SMJ[SeamMatrixBuildJob]
        SD[Analysis::SectionDetector]
        TA[Analysis::TransientAligner]
        SS[Analysis::SeamScorer]
        SMB[Analysis::SeamMatrixBuilder]
    end
subgraph "Render"
        SEG["Render::Segmenter<br/>v2 single-pass fMP4"]
        BRR["Render::BridgeRenderer<br/>crossfade/tempo/hard-cut"]
        SMX["Render::StemMixer<br/>8 stems max, gain map"]
    end
subgraph "Playback"
        PJ[SegmentPumpJob]
        TRJ[TakeRenderJob]
        COMP[Playlist::Composer]
        STRM[StreamsController]
    end
subgraph "Cut lifecycle"
        REC["Cuts::Recorder<br/>ordered CutEvents + implicit feedback"]
        EXP["Cuts::Exporter<br/>concat + loudnorm -14 LUFS"]
        PUB["BlishPublishable → ports/import"]
    end

    MEDDB --> MS --> W & T & ST & COH
    T --> SDJ --> SD --> PY1 --> SC
    SC --> SMJ --> SMB --> TA --> PY2
    SMB --> SS --> SEAM
    PJ & TRJ --> SEG --> FFMPEG --> SG
    SEAM --> BRR --> FFMPEG
    ST --> SMX --> SG
    SG --> COMP --> STRM
    REC --> EXP --> FFMPEG --> PUB
```

## Rendering modes

| Mode | Entry | Path | Notes |
|---|---|---|---|
| `masters` | `Segmenter#call` | `render_masters_single_pass` — one ffmpeg → HLS fMP4 + `init.mp4`, short-tail merge | pipeline_version 2; freshness via `stale?` |
| `split_track` / `stems` | `Segmenter#call` | legacy per-window grid (`compute_grid`) | kept for stem-capable takes |
| bridge | `BridgeRenderJob` | `BridgeRenderer` → `hard_cut` / `tempo_bridge` / `crossfade` (default) fMP4 | persists `seam.bridge_path` |
| stem mix | `MixersController` | `StemMixer` ≤8 stems, per-stem gain, sparse mute envelopes | digest-cached as `Segment` rows |

## Cache management

`Triptych::Segment` is a managed cache, not just metadata: unique `recipe_digest`, `last_used_at` LRU touch on every served/pumped segment, `evict_stale` (age-based) and `enforce_ceiling!` (2 GiB `MAX_CACHE_BYTES`) run inside both pump jobs. See `app/models/triptych/segment.rb`.

## Cut/EDL derivation

```text
Session (splice_log + live segments)
  └─ Cuts::CutRibbon#call
      ├─ Cuts::Recorder#finalize! → ordered CutEvents
      │     (segment | seam | feedback kinds; implicit hold/bail @ 8s thresholds)
      ├─ session.state = closed
      └─ CutsExportJob → Cuts::Exporter
            ├─ build_edl: walk CutEvents, close intervals at seam events
            ├─ ffmpeg concat demuxer + loudnorm (-14 LUFS)
            ├─ outputs: .flac | .mp3 | .wav + waveform.png
            └─ cut.render_state → ready
```

## Key files

| Stage | File |
|---|---|
| MED sync | `app/services/triptych/ingest/med_sync.rb` |
| Section detection | `app/services/triptych/analysis/section_detector.rb`, `app/jobs/triptych/section_detect_job.rb` |
| Alignment | `app/services/triptych/analysis/transient_aligner.rb` |
| Seam matrix & scoring | `app/services/triptych/analysis/seam_matrix_builder.rb`, `seam_scorer.rb` |
| Segmentation | `app/services/triptych/render/segmenter.rb` |
| Bridge render | `app/services/triptych/render/bridge_renderer.rb` |
| Stem mix | `app/services/triptych/render/stem_mixer.rb` |
| Playlist | `app/services/triptych/playlist/composer.rb` |
| Cut record/export | `app/services/triptych/cuts/{recorder,exporter,cut_ribbon}.rb` |
| ffmpeg wrapper | `lib/triptych/ffmpeg_helper.rb` (Open3, timeout, one retry) |

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [schema ERD](diagram-schema-erd.md)
