---
type: report
name: storyboard-summary
description: Project completion summary for the Triptych Storyboard — spec review, phase outcomes, decisions, deviations, and known gaps
date: 2026-12-08
status: complete
spec: STORYBOARD_SPEC.md
tracker: STORYBOARD_TRACKER.md
---

# Triptych Storyboard — Project Summary

**Date:** 2026-12-08 · **Software:** VAMP / triptych-engine · **Tests:** 271 runs, 1,448 assertions, 0 failures

## Contents

1. [What Was Built](#1-what-was-built)
2. [Phase Outcomes vs Spec](#2-phase-outcomes-vs-spec)
3. [Key Decisions](#3-key-decisions)
4. [Deviations from Spec](#4-deviations-from-spec)
5. [Known Gaps & Caveats](#5-known-gaps--caveats)
6. [Operational Notes](#6-operational-notes)

## 1. What Was Built

A complete storyboard pipeline inside `engines/triptych-engine` for planning, generating, timing, and exporting visual sequences (plates) synchronized to music across the three Triptych realms — culminating in the **Elsewhere Lens**, a radio-player stage that displays approved imagery following the playhead.

The pipeline: **Scene** (one per song per realm) → **Frame** (timed visual segments) → **Plate** (generated or uploaded imagery) → approval → animatic export (MP4) and/or live playback in the radio player.

## 2. Phase Outcomes vs Spec

### S0 — Schema and objects ✓
Obj-backed `Board`/`Scene`/`Frame`/`Plate` models on the SchemaBridge STI system, seeds creating one board per realm with scenes for all songs. Ordering uses `COALESCE(seq, 0), created_at` — no position column exists.

### S1 — Scene editor shell ✓
Scene index (board view), editor with prompt/notes panel (motif, elsewhere cue, intertitle feeding generation), frame list, waveform timeline with playback.

### S2 — Generation and batching ✓
`PromptComposer` (realm visual language + motifs + elsewhere cues + lyric influence, negative constraints, provenance in `generation_meta`), `PlateGenerator` on flux-schnell 9:16 webp, async finalize pipeline (poll → download → WebP + thumbnail → auto-activate → frame returns to draft), `BatchPlan` with canary-first gating. Live Replicate smoke passed end-to-end.

### S3 — Timing, lyrics, structure ✓
`StructureAligner` fallback for unmeasured songs (order-preserving, marked `estimated`, never presented as measurement); ordinal-addressed snap targets portable across renditions; `timing_snapshot` with re-profile change detection ("timing changed — review" banner; approved frames never move silently). Editor: three structural rows (sections/lyrics/beats) with L/B toggles, drag/resize/snap interactions, read-only click-to-seek lyrics rail, snap-to-section/line actions, visible-only transition suggestions.

### S4 — Elsewhere row and rhyme lint ✓
Triptych row: same song across all three realms side-by-side, percent-positioned frame strips (honest cross-rendition alignment when durations differ), shared playhead, inline editable cues. `RhymeLint`: four concept-bible invariants as non-blocking warnings (shared thread, lyric leak, entropy contact, resolution). Shuffle-5 for non-linearity stress testing.

### S5 — Sequence and animatic export ✓
`Animatic::Exporter`: per-frame holds, ken-burns motion via zoompan, audio muxing with fades, silent-film-card intertitles (wrapped ~30 chars, per-line centered drawtext, DejaVu Serif Bold), 720×1280 24fps MP4. `render_sequence` concatenates scenes with silent-audio normalization and re-encoded concat. Background job with JSON status polling and atomic re-render. `Projection` recomputed per render, never stored (per D-8). Visually verified with real generated plates and real soundtrack audio.

### S6 — Player hook / Elsewhere Lens ✓
`frames.json` contract serving approved-only frames with fallback material. Radio player stage behind `?visuals=1`: follows playhead by listening to decks (zero transport changes), full fallback chain (plate → first approved frame → key art → gradient), M/B/E realm letters switching imagery mid-song at the same song-relative offset, `prefers-reduced-motion` respected.

## 3. Key Decisions

| ID | Decision | Rationale |
|----|----------|-----------|
| SD-15 | flux-schnell @ 4 steps | Replicate 422s schnell above 4 inference steps; 12-step quality requires flux-dev (~8× cost). Canary review is the quality gate. |
| — | DejaVu Serif Bold for intertitles | Realm fonts are WOFF2, unusable by ffmpeg/freetype. TTF vendoring deferred. |
| — | Approval invalidation | Activating a different plate drops an approved frame back to draft — approve *after* choosing imagery. |
| — | Re-encode concat over stream copy | Stream-copying AAC segments leaves timestamp gaps at seams. |
| — | Radio-break gaps disabled in v1 | Spec recommendation; projection treats scenes as contiguous. |

## 4. Deviations from Spec

1. **Shuffle-5 smoke used 4 scenes**, not 5 random — only 4 generated plates existed at validation time. The pipeline is count-agnostic.
2. **Beat snapping is layer-gated**: beats only participate in snapping when the B layer is visible, keeping default snapping coarse.
3. **Open-ended frames** (`out_ms` nil) hold to end-of-soundtrack with a 5s fallback when no audio exists — spec did not define this edge case.

## 5. Known Gaps & Caveats

- **the-gondolier has no lane audio** — silence in its exports is correct behavior, not a muxing failure. Coverage gap is in the lane data, not storyboard code.
- **New files under `lib/triptych/` require a server restart** — the engine's Zeitwerk loader scans once at boot, unlike normal Rails autoloading. This also applies to routes in `engine.rb`.
- **`frames.json` route ordering matters**: it must precede `storyboard/:realm/:song_key` or `frames` is swallowed as a song key.
- **Test pollution hazard**: `ENV["RAILS_ENV"]` assignment inside a runner script is too late — use `bin/rails runner -e test` or env prefix. One incident wrote test data into dev.
- **Plate storage is environment-aware** (test → `tmp/storyboard-test`) after a cleanup bug wiped real dev plates; originals were recovered from surviving Darkroom downloads at zero cost.

## 6. Operational Notes

- **Ragnar embedder warm-up is opt-in** (`RAGNAR_WARM_UP=1`): dev boots dropped 4.39 GB → 153 MB peak RSS and 45s → 7.5s. Embedder lazy-loads on first real use.
- Editor workflow: edit prompt fields → generate/upload plate → activate → time on timeline → approve → export. The scene editor has an expandable guide.
- Radio layout: vertical stack on mobile; three-across (Radio, Stage, Program Log) at ≥1240px when visuals are enabled.
