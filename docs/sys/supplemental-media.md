---
type: report
name: supplemental-media
title: Supplemental — Media Internals (Segmenter, Playlist, Splice, Cuts, Bridges)
description: Deep dive into rendering, playlist virtualization, splice scheduling, cut recording/export, and seam/bridge analysis
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, supplemental, media, ffmpeg, hls, splice, edl]
---

# Supplemental — Media Internals

← [ARCHITECTURE](../ARCHITECTURE.md)

## Render::Segmenter (`app/services/triptych/render/segmenter.rb`)

Two pipelines selected by `mode`:

- **`masters` (pipeline v2)** — `render_masters_single_pass` runs one ffmpeg invocation with `-hls_segment_type fmp4 -hls_fmp4_init_filename init.mp4` across the entire take, then reconciles ffmpeg's segment list into `Segment` rows (merging tails shorter than ~1.5s into the prior segment). Freshness is `stale?` — skipped when segments exist and the recipe is current.
- **stem modes (`split_track`, `stems`, etc.)** — legacy `compute_grid` + per-window renders, retained for stem-capable takes since the single-pass path operates on the mixed master only.

`stale?` compares the take's `transient_map_path`/`master_path` and recipe digest; `Segment` rows are upserted by `recipe_digest` (unique index) so re-renders replace in place.

## Playlist::Composer (`app/services/triptych/playlist/composer.rb`)

Builds a **virtual segment sequence space**: walks `session.splice_log` replaying each prior take up to its splice boundary, then appends the current take from the boundary onward. Emitted playlist uses `#EXT-X-MAP` whenever `take_id` changes and `#EXT-X-DISCONTINUITY` at each transition; `StreamsController#segment` resolves `actual_seq` per take so the client only sees contiguous virtual seqs. `complete?` emits `ENDLIST` when `session.state == "closed"` or the last take's `segment_status == "ready"`.

`Playlist::AlbumComposer` is the album analogue — a flat static playlist across ordered album tracks with per-take MAP/discontinuity, no splice log.

## Splice::Scheduler (`app/services/triptych/splice/scheduler.rb`)

`schedule(session, seam, quantize:)`:
1. `resolve_target` — `"section"` → next section boundary vs `session.playhead`; `"bar"` → nearest bar via `beats_per_bar`/`first_downbeat_offset` + `tempo_groups`, falling back to section boundaries.
2. Records a `CutEvent(kind: "seam")` on the in-flight cut path and appends `{from_take_id, to_take_id, splice_time, splice_segment}` to `session.splice_log`.
3. Sets `session.current_take = seam.to_section.take`.
4. Enqueues `BridgeRenderJob` and `SegmentPumpJob(session.id, target[:segment])` — the pump then renders the *new* current take from that sequence.

`cancel` pops the last log entry and restores `current_take_id`; composer replay makes it effective immediately. The seam's `plays` counter is incremented at record time by `Cuts::Recorder`.

## Cuts (`app/services/triptych/cuts/`)

- **`Recorder#finalize!`** — replays session history into ordered `CutEvents`: each rendered segment becomes a `segment` event with `source_in/source_out`; each `splice_log` entry becomes a `seam` event with `cut_time`. Implicit feedback: section-crossed >8s ⇒ `held`; section-crossed <8s before splice ⇒ `bailed` (updates `Seam.held/bailed`).
- **`Exporter`** — `build_edl` turns ordered events into `{take_id, source_in, source_out, seam_id}` intervals, writes a concat file, runs ffmpeg concat demuxer → `loudnorm -14 LUFS` → FLAC (default)/MP3/WAV + `waveform.png`; `cut.render_state` transitions `pending → rendering → ready|failed`.
- **`CutRibbon#call`** — `Recorder#finalize!` on the session's first cut, `session.update!(state: "closed")`, `CutsExportJob.perform_later(cut.id)`. Invoked from `CutsController#create` / stage ribbon UI.

## Render::BridgeRenderer & StemMixer

- **`BridgeRenderer.render(seam)`** — requires both sections' masters; `hard_cut` (concat), `tempo_bridge` (atempo stretch), default `crossfade` (acrossfade over `crossfade_ms`, `center_crossfade` option); writes fMP4 under the bridge dir and persists `seam.bridge_path`.
- **`StemMixer`** — up to 8 stems, per-stem gain from session `mixer_state`, optional `sparse` region muting via `active_regions` envelopes; keyed by `recipe_digest` (stem ids + roles + gains + in/out) and stored as `Segment` rows for cache reuse.

## Analysis

- **`SeamMatrixBuilder`** — generates shift (same work, different take), change (same cohort, different work), and self (adjacent same-take) candidate pairs; runs `TransientAligner` → `align.py`; scores via `SeamScorer` (correlation .30, tempo .30, energy .20, kind-affinity .15, spectral .05); upserts `Seam` rows with `scorer_version`.
- **`SectionDetector`** — shells out to `section_detector.py` (JSON output), replaces `take.sections`, sets `segment_status = ready|failed`.
- **`MedSync`** — read-only SQLite connection to MED `catalog.db`; maps available non-duplicate full-mix entries to `Work` (via `find_or_create_from_med` — `cover_of`/`mashup_of`/normalized title), `Take` (`med_entry_id`, `suno_id`, `master_path`, `transient_map_path`), `StyleCohort`, and `Stem` records; marks new takes `pending` for detection.

## Recommend::Dealer (`app/services/triptych/recommend/dealer.rb`)

Four slots — `deepen` (same take, later section), `shift` (same work, different take), `change` (cross-work seams), `wild` (random ready) — each filtered by the active `Spread`'s `pool_query`/`phase_mapping` and per-session novelty, then `apply_slot_weight` reorders by `SessionPhase`-derived weights. Called by `DealsController` and `BeaconsController` for panel refresh.

## Phases

`SessionPhase` derives the phase (spread present → elapsed fraction of `phases` array; otherwise current `Section.kind` → WritersRoom's `SECTION_TO_PHASE` mapping). `PhaseBroadcaster.broadcast_if_changed` sends `{phase, section, at}` to `SessionChannel` + `writers_room:triptych:phase_changes`.

## Key files

| Component | File |
|---|---|
| Segmenter | `app/services/triptych/render/segmenter.rb` |
| Playlist composers | `app/services/triptych/playlist/{composer,album_composer}.rb` |
| Splice scheduler | `app/services/triptych/splice/scheduler.rb` |
| Cuts | `app/services/triptych/cuts/{recorder,exporter,cut_ribbon}.rb` |
| Bridge/stems | `app/services/triptych/render/{bridge_renderer,stem_mixer}.rb` |
| Analysis | `app/services/triptych/analysis/*` |
| Ingest | `app/services/triptych/ingest/med_sync.rb` |
| Dealer/phases | `app/services/triptych/recommend/dealer.rb`, `app/services/triptych/phases/*` |

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [supplemental-narrative](supplemental-narrative.md)
