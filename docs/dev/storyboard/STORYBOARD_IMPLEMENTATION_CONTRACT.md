---
type: spec
name: storyboard-implementation-contract
description: Host-verified implementation corrections for Triptych Storyboard Spec v0.1
date: 2026-12-08
version: triptych 0.1.0 · storyboard-spec 0.1 · VAMP host
status: active
---

# Storyboard Implementation Contract

This note records the binding host-level corrections to `Triptych Storyboard — Spec v0.1`. The dream-map vocabulary and build order remain intact; these points adapt the spec to the actual VAMP/Triptych/Darkroom infrastructure.

## Confirmed decisions

1. Changing the active Plate on an approved Frame invalidates approval and returns the Frame to `draft`.
2. Generation uses Darkroom `text_to_image`; the spec's `image_generator` slug is stale.
3. `flux-schnell` is the default fast model, but generation requests default to **12 inference steps** rather than the stock 4-step output.
4. v1 generation is text-only. Reference-image/anchor iteration is deferred and model-gated.
5. Darkroom generation is asynchronous. Plate jobs must store prediction references where available and poll for completion; they must not expect synchronous output URLs.
6. `caller_ref` is not durable Darkroom provenance today because unknown input keys are dropped during schema validation.
7. ActionCable is not enabled in VAMP. Pending plate/export UI uses short polling unless cable is deliberately introduced later.
8. AudioProfiler is the primary timing source. Its float seconds are normalized once by `Triptych::Storyboard::TimingSource` into integer milliseconds.
9. `StructureAligner` and even splitting are fallbacks only. Timing quality must remain visible as `measured`, `estimated`, or `none`.
10. Incomplete lane soundtracks are coverage warnings, not seeding failures.
11. Realm key art uses the existing LAB assets:
    - `assets/LAB/meantime.png`
    - `assets/LAB/blind_love_atheist.png`
    - `assets/LAB/entropy_and_atrophy.png`
12. Browser intertitles use realm web fonts. ffmpeg burn-in may vendor those fonts later if licensing permits.
13. Radio-break gaps in Sequence are optional/deferred and are not part of the first export path.

## Implemented backend vocabulary

- `Triptych::Storyboard::Board`
- `Triptych::Storyboard::Anchor`
- `Triptych::Storyboard::Scene`
- `Triptych::Storyboard::Frame`
- `Triptych::Storyboard::Plate`
- `Triptych::Storyboard::Seed`
- `Triptych::Storyboard::SongTiming`
- `Triptych::Storyboard::TimingSource`
- `Triptych::Storyboard::LyricsReference`
- `Triptych::Storyboard::Skeleton`

## Seed command

```bash
bin/rails triptych:storyboard:seed
```

Seeding is idempotent. It creates/updates the first three Boards, their Anchors, seventeen Scenes per Board, and one draft full-song held Frame with a stub Plate for each Scene when a Scene has no frames yet.
