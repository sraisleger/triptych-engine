---
type: tracker
name: storyboard-tracker
description: Implementation tracker for Triptych Storyboard Spec v0.1 plus VAMP audio-profiler timing integration addendum
date: 2026-12-07
version: triptych 0.1.0 · storyboard-spec 0.1 · VAMP host
spec: Triptych Storyboard — Spec v0.1 (export).md
status: active
---

# Triptych Storyboard — Implementation Tracker

**Spec:** [`Triptych Storyboard — Spec v0.1 (export).md`](<Triptych Storyboard — Spec v0.1 (export).md>)  
**Supporting docs:** [`purgatory-concept-bible.md`](purgatory-concept-bible.md), `gemini-design-response.md`, and the three dream-map PDFs in this folder.  
**IDs:** `SB-###` · **Size:** S / M / L

> **Binding constraints:** implement from the VAMP app root. New runtime code lives in `Triptych::Storyboard`. No WritersRoom references. No new tables or migrations without explicit operator sign-off. Generated/uploaded imagery must not reach players until approved. Lyrics are timing/structure first; prompt influence is a dial and defaults `off` for the first three Boards.

## Contents

- [Host-context verification](#host-context-verification-2026-12-07)
- [Design issues to resolve before implementation](#design-issues-to-resolve-before-implementation)
- [Dependency order](#dependency-order)
- [S0 — Discovery, contracts, and seed data](#s0--discovery-contracts-and-seed-data)
- [S1 — Model and hand-built editor](#s1--model-and-hand-built-editor)
- [S2 — Generation and batching](#s2--generation-and-batching)
- [S3 — Timing, lyrics, and structure](#s3--timing-lyrics-and-structure)
- [S4 — Elsewhere and rhyme lint](#s4--elsewhere-and-rhyme-lint)
- [S5 — Sequence and animatic export](#s5--sequence-and-animatic-export)
- [S6 — Player hook](#s6--player-hook)
- [Decisions log](#decisions-log)
- [Open operator questions](#open-operator-questions)

## Host-context verification (2026-12-07)

These are host/VAMP facts the original spec author could not see. They should be treated as current implementation truth unless re-verified immediately before coding.

### AudioProfiler timing data — mostly already exists

- `AudioProfiler::Pipeline::STAGES = [:acoustic, :semantic, :lyric_sync]`; lyric-sync is implemented, not hypothetical.
- `audio_profiles.sections_data` stores lyric-sync output. Shape:
  - `sections`: `{label, kind, start, end, confidence, raw_start, snapped}`
  - `lines`: `{index, section, text, start, end, confidence, heard}`
  - `unmatched_lines`, `coverage`, `transcript_chunks`, `delivery`, `version`, `engine`, `transcribed_at`
- Profiler times are **float seconds**, while the storyboard contract wants integer **milliseconds**. `TimingSource` must own the conversion.
- `audio_profiles.acoustic_data.beat_times` exists and is also float seconds. Example Absolution profile: 685 beats, duration 292.8s.
- Current development coverage: 72 profiles, 72 with a `lyric_sync` stage marker, 62 with non-empty sections, 65 with non-empty lines, 6 explicitly skipped for no lyrics.
- `sections_data.transcript_chunks` is persisted for reuse, but `AudioProfile#as_profile_json` intentionally omits it.
- `DeliveryAnalyzer` already annotates aligned lines against the beat grid; storyboard can reuse this as reference metadata but does not need it for v1 timing.
- `Triptych::Section` is real table-backed MED/stem-world data, but it belongs to `triptych_takes`; there is still no clean general join from playlist items/profiles to takes. It should be a fallback only, not the primary source.
- **Consequence:** `TimingSource` should be a thin profiler-first adapter. `StructureAligner` is a fallback for missing/unmatched data, not the main path.

### Playlist linkage and lane coverage

- `Triptych::Playlists::Item` already has `audio_profile_id`, `file_path`, `snapshot`, `audio_profile`, `live_profile`, and `stream_url`.
- `live_profile` falls back to matching a complete profile by basename if `audio_profile_id` is stale.
- Current realm lanes are incomplete and uneven:
  - Meantime: 13 item rows, but at least one row is not one of the canonical 17 (`meantime`); missing canonical keys include `diminishing-returns`, `distancing`, `eurydice`, `mood-im-in`, `outlandish`.
  - Blind Love Atheist: 9/17 canonical keys present.
  - Entropy & Atrophy: 13/17 canonical keys present.
- Renditions differ materially across lanes. Example: `a-long-and-dead-end-road` is ~246s in Meantime, ~232s in BLA, and ~229s in Entropy. This makes the addendum's ordinal/proportional alignment rule important.
- Some current profiles have useful line times but zero derived sections (`the-gondolier` examples). Some have low alignment coverage (Entropy `eurydice`, coverage ~0.27). Timing quality display is therefore mandatory, not decorative.
- One item name/profile pair needs operator review: Entropy `Outlandish` points at `public/audio/catalog/15-Absolution/Outlandish-3.mp3`; the profile title is correct, but the folder is suspicious.

### Darkroom / image generation reality

- The actual enabled tool slug is **`text_to_image`**, not `image_generator`.
- No `image_generator` tool exists in the current Darkroom development database. The older `Triptych::MediaPipelines` defaults to `image_generator` and should be treated as stale, not copied blindly.
- `text_to_image` required input: `prompt`; optional input: `negative_prompt`; output port: `image`.
- Enabled generation models are currently only:
  - `black-forest-labs/flux-schnell` — default; supports `aspect_ratio` including `9:16`, `seed`, `num_outputs`, `output_format`; **no image input**.
  - `black-forest-labs/flux-dev` — supports an `image` input in addition to prompt; can potentially serve reference-image/iteration workflows.
- Many additional text-to-image models exist disabled, some with image inputs. No video tool slug is currently present.
- `Darkroom::PublicApi.list_tools` returns only slug/description/default_model, **not detailed input schema**. The spec's plan to detect reference-image support through `MediaGen.list_tools` is not currently implementable without extending that API or adding a storyboard-side capability adapter.
- `PublicApi.execute_tool` returns a `Darkroom::Prediction` object in-process for Replicate models. It is async; it does **not** return a finished `{url: ...}` result immediately. OpenRouter-backed models also normalize through a `Prediction` record.
- `caller_ref` is merged into input before validation, but unknown keys are dropped by `Darkroom::ParameterSet#validate`; therefore `caller_ref` is **not durable prediction provenance** today. Do not rely on it for mapping plates back to predictions.

### UI/runtime infrastructure

- `Triptych::Stylesets` already includes the three realm entries and Night control tokens.
- LAB key art exists, but filenames are not simply `LAB/<realm>.png`:
  - `LAB/meantime.png`
  - `LAB/blind_love_atheist.png`
  - `LAB/entropy_and_atrophy.png`
- VAMP currently comments out `require "action_cable/engine"`; development cable config is async anyway. Use short polling for pending plates/exports in v1 unless ActionCable is deliberately enabled.
- `Triptych::FfmpegHelper` is only a command wrapper. `Cuts::Exporter` provides a useful concat/loudnorm pattern but is audio-only; animatic video composition is new work.
- No realm font files are installed locally (`fc-match` falls back to DejaVu). ffmpeg intertitle burn-in needs either vendored font files, another available font decision, or pre-rendered transparent PNG overlays.

## Design issues to resolve before implementation

These are not reasons to reject the spec, but they should be corrected in implementation rather than copied literally.

1. **Approval ambiguity — important.** The spec says only an approved Frame's active Plate is served, but Plate approval is not modeled. If a Frame is approved and the user later activates a different Plate, unreviewed imagery could air. Recommended invariant: changing `active_plate_id` on an approved Frame either reverts that Frame to `draft`, or approval stores an explicit `approved_plate_id` and only that plate is served. Pick one before S1.
2. **Tool slug mismatch.** Use `text_to_image` unless an `image_generator` alias is deliberately added in Darkroom. Do not build against the stale slug.
3. **Prediction mapping.** `PlateJob` cannot depend on synchronous URLs or durable `caller_ref`. It must store the returned prediction id/reference immediately where the transport allows it, then poll/update the Plate. Batch mapping needs the same treatment.
4. **Reference-image capability detection.** `MediaGen.list_tools` does not expose schema. Either extend the adapter/API or use explicit per-model capability config for v1. Text-only anchors must remain the default.
5. **Sequence gaps for radio breaks.** This is plausible but should not be part of the first animatic export path. It couples visual sequencing to a scheduling system that is still being tuned. Keep it optional and defer until the base projection works.
6. **Board/lane coverage.** Seed all 17 Scenes per realm, but do not pretend the current lanes are complete soundtracks. Board coverage and soundtrack coverage must be separate metrics.
7. **Timing labels.** Profiler labels come from lyric file section names plus inferred gaps, not authoritative musical ground truth. Quality badges must distinguish measured lyric alignment, inferred gaps, estimated structure, and no data.
8. **Intertitle rendering.** Browser overlay is straightforward. ffmpeg burn-in is not, because realm fonts are web fonts and not local font files. Decide the font/overlay strategy before S5.

## Dependency order

```
SB-000 verification/spec corrections
  └─► S0 model + seed + TimingSource contract
        └─► S1 hand-built editor (highest-value milestone)
              ├─► S2 generation
              └─► S3 advanced timing/lyrics
                    └─► S4 Elsewhere/RhymeLint
                          └─► S5 Sequence/Animatic
                                └─► S6 player hook
```

S1 must remain useful even if generation, lyric influence, and export are never finished.

## S0 — Discovery, contracts, and seed data

- [x] **SB-000** (S) Re-verify the host facts in this tracker immediately before implementation; record any drift here before changing code
- [x] **SB-001** (S) Write a small implementation-contract note in `prj/` correcting `image_generator` → `text_to_image`, async `Prediction` behavior, approval invalidation policy, and key-art filename mapping
- [x] **SB-002** (M) Implement `Triptych::Storyboard::{Board,Anchor,Scene,Frame,Plate}` STI models over `objs`, following `Radio::Break` conventions: `SchemaBridge.ensure_models!`, `data_attr`, vocab validations, active/ordered scopes, soft deletion
- [x] **SB-003** (S) Decide and encode approval semantics for plate activation (`active_plate_id` change invalidates approval vs explicit `approved_plate_id`)
- [x] **SB-004** (M) Build a dream-map extraction script in `scripts/` that uses `pdftotext -layout` and parses each PDF into structured scene hashes: title, theme label, intertitle, motif paragraph, motif tags, elsewhere text. Validate all 17 canonical titles per realm
- [x] **SB-005** (M) Create `data/storyboard/{meantime,blind_love_atheist,entropy_and_atrophy}.yml` seed files from the extraction plus concept-bible anchors/palette/portal/thread metadata. Keep generated YAML reviewable; do not commit parser output blindly if cards are malformed
- [x] **SB-006** (M) Add idempotent `triptych:storyboard:seed` rake task: upsert 3 Boards, Anchors, and 17 Scenes each keyed by `(realm, song_key)`; validate keys against `Radio::SongKey` lyrics files and report missing lane items as warnings, not failures
- [x] **SB-007** (S) Add model/integration tests proving idempotency, vocab validation, parent/child relationships, and canonical 17-scene coverage
- [x] **SB-008** (M) Implement `TimingSource` + `SongTiming` value object behind an injectable adapter seam. Normalize profiler seconds → integer milliseconds. Include per-layer quality and versions
- [x] **SB-009** (S) Add a read-only timing inspection/debug endpoint or rails script for one song before building UI: show duration, sections, lines, beats, coverage, and quality exactly as `TimingSource` sees them
- [x] **SB-010** (S) Implement the basic lyric-reference loader for `data/lyrics/*.md` ordered sections/lines, reusing existing loader behavior where possible rather than duplicating parsing logic

**S0 status 2026-12-08:** backend foundation implemented and tested: models, seed extraction/YAML/rake task, TimingSource, LyricsReference, timing inspection script. `Skeleton` exists and is tested but is not yet wired into the editor, so it remains tracked in S1.

## S1 — Model and hand-built editor

- [x] **SB-100** (M) Add `/trip/storyboard` routes/controllers: index redirect, Board show, Scene editor show/update, Frame create/update/destroy, Plate upload/stub/activate
- [x] **SB-101** (M) Build Board contact-sheet Phlex view with realm tabs, realm styleset injection, alphabetical scene grid, stub/draft/approved text+brightness chips, board coverage, soundtrack coverage, and key-art/held-frame fallback
- [x] **SB-102** (L) Build Scene editor three-zone layout: Frames rail, Stage/plate stack, Prompt & Notes rail, and bottom timeline shell. Follow existing Phlex/self-contained CSS/token rules; no ERB/Tailwind/new build step
- [x] **SB-103** (M) Implement upload plates with sanitized filenames, WebP conversion/max long edge, thumb generation, `public/storyboard/<realm>/<song_key>/` storage, and multipart controller handling
- [x] **SB-104** (S) Implement stub plates/held frames so every Scene is visually usable before imagery exists
- [x] **SB-105** (M) Implement plate activation plus the chosen approval invalidation semantics; explicit approve/retire/redraft transitions mirroring radio breaks
- [x] **SB-106** (M) Implement inline Scene text editing: motif, intertitle, elsewhere, anchors, motion note; PATCH-on-blur behavior with safe fallback for non-JS form posts
- [x] **SB-107** (M) Implement basic timeline using `Playlists::Waveform` and real audio playback/scrubbing, with one default full-song Frame per Scene
- [x] **SB-108** (M) Implement frame splitting and manual in/out editing. Structural snapping can be basic in S1; full drag/resize/snapping belongs to S3
- [x] **SB-109** (M) Implement “Draft from structure” using `TimingSource`: one draft Frame per section where measured sections exist, merging very short neighbors; fallback to even split or full-song hold. Each frame gets a stub plate/caption
- [x] **SB-110** (S) Add quality badges (`MEASURED / ESTIMATED / NONE`) and never present inferred/even-split timings as measurements
- [x] **SB-111** (M) Add Stimulus controllers `storyboard_board`, `storyboard_scene`, `storyboard_timeline`, `storyboard_plates` with the keyboard map from the spec; honor reduced motion and aria-live status updates
- [x] **SB-112** (M) Host integration tests for manual end-to-end operation: seed → open Board → upload plate → activate → approve → confirm approved-only read contract fixtures. Include keyboard-independent form fallbacks

**S1 status 2026-12-08 — COMPLETE:** server-form editor live at `/trip/storyboard` with realm styleset injection, contact-sheet coverage, WebP+thumb upload pipeline, plate activation/approval invalidation, PATCH-on-blur scene text editing, waveform playback/scrubbing timeline, frame splitting at playhead, draft-from-structure wiring, and timing quality badges. Adaptations from spec: timeline sits at top rather than bottom; keyboard map is partial (space/arrows — L/B layer toggles arrive with S3 timing layers); held-frame stubs render intertitle text rather than Board key art.

## S2 — Generation and batching

- [x] **SB-200** (M) Implement `PromptComposer` using `Triptych::Prompts`: Board style bible + locked Anchor fragments + visual motif + aspect/palette + rhyme constraint parts, returned transparently as parts plus final prompt
- [x] **SB-201** (S) Add Board/Scene `lyric_influence` settings (`off/themes/lines/full`) and ensure `off` means no lyric content enters prompts. Record effective setting on every Plate
- [x] **SB-202** (M) Implement `PlateGenerator` against `Adapters::MediaGen` using `text_to_image`; support aspect ratio, negative prompt, seed, model selection, output format, derived-from plate metadata
- [x] **SB-203** (M) Resolve prediction provenance/mapping: store Darkroom prediction id/reference on Plate where available, poll status, download completed output, mark `ready/failed`. Do not rely on synchronous result URLs or durable `caller_ref`
- [x] **SB-204** (M) Implement `PlateJob` and short polling endpoint/view updates. Assume no Turbo Streams unless ActionCable is intentionally enabled
- [-] **SB-205** (M) Add reference-image/iteration capability handling. Text-only anchors are mandatory; image references only for explicitly supported models. `flux-dev` is the current candidate, `flux-schnell` is text-only
- [x] **SB-206** (M) Implement `BatchPlan`: missing approved-scene count, model/cost estimate where possible, canary-first state machine, batch unlock only after canary approval
- [x] **SB-207** (M) Implement BatchPlan UI sheet and Board generate-missing flow with honest model/cost/estimate display
- [x] **SB-208** (S) Add one live dev smoke for a single plate generation and document the exact model, cost/latency if available, output dimensions, and failure modes
- [x] **SB-209** (M) Tests with injected MediaGen backend: prompt composition, lyric influence provenance, pending→ready/failure transitions, canary gate, plate derivation

**S2 status 2026-12-08:** PromptComposer, PlateGenerator (flux-schnell, 4 steps — provider hard cap, 9:16, webp), GeneratePlateJob/PlateJob launch+poll+finalize pipeline, MediaGen `prediction_status` passthrough, canary-gated BatchPlan, board batch panel, per-frame generate buttons, and pending auto-reload polling are implemented and tested with injected backends (12 runs green). SB-205 reference images deferred per SD-12. SB-208 live smoke PASSED 2026-12-08: real Replicate flux-schnell generation end-to-end in dev (prediction launched, polled to succeeded, output downloaded locally, WebP+thumb written, plate activated, frame returned to draft). First launch surfaced the 4-step hard cap -> SD-15. **S2 COMPLETE.**

## S3 — Timing, lyrics, and structure

- [x] **SB-300** (M) Extend timeline rows: waveform/energy, sections, lyric lines toggle (`L`), beat ticks toggle (`B`), frame blocks. Use measured profiler data when present
- [x] **SB-301** (M) Implement drag/resize/snap interactions with section/line/beat snap targets, ordinal-based `Frame.data.snap` as source of truth and millisecond cache as rendition-specific resolved timing
- [x] **SB-302** (M) Implement `StructureAligner` fallback for profiles with lyric structure but no measured line/section times: order-preserving alignment, syllable/bar-span proportional distribution, quality `estimated`
- [x] **SB-303** (M) Implement line/section ordinal alignment across renditions for shared-playhead scenarios; raw-ms alignment only when durations match closely
- [x] **SB-304** (M) Store `timing_snapshot` on Scene including versions/source quality/duration; detect re-profile changes and show “timing changed — review” without moving approved frames silently
- [x] **SB-305** (M) Build read-only lyrics rail in Scene editor, section-aligned where possible; clicking a line seeks the playhead; clearly separate reference use from prompt injection
- [x] **SB-306** (S) Implement intertitle in/out timing and snap-to-line/section-start actions
- [x] **SB-307** (S) Add transition/motion suggestions from energy/vocal presence as visible suggestions only, never auto-applied
- [x] **SB-308** (M) Tests: seconds→ms normalization, measured sections/lines, zero-section-but-lined profiles, low-coverage profiles, estimated fallback, rendition ordinal alignment, timing-change review behavior

**S3 status 2026-12-08 — COMPLETE:** StructureAligner order-preserving fallback (syllable-weighted, marked estimated); TimingSource integrates it when measured structure absent; timing_snapshot capture on draft/approve with re-profile change banner (frames never moved); ordinal-addressed snap targets with cross-rendition resolve_ordinal; timeline renders section/line/beat rows with L/B toggles; frame drag-move/edge-resize with 300ms snap window (beats only when B layer visible) submitting PATCH with snap_json metadata; lyrics rail with click-to-seek and playback highlighting; snap_in/out section/line server actions; visible-only transition suggestions. Fixed generate_canary/batch redirect literal-interpolation bug. 5 focused timing tests green; full suite 109 runs/763 assertions.

## S4 — Elsewhere and rhyme lint

- [x] **SB-400** (M) Build Elsewhere triptych row at `?view=triptych`: same song in all three realms, per-realm stylesets, compact plate stacks, shared playhead
- [x] **SB-401** (M) Implement cross-realm rendition alignment using section ordinal/proportional positioning when durations differ
- [x] **SB-402** (S) Implement editing of `elsewhere` cues from the row without hiding the per-realm prompts
- [x] **SB-403** (M) Implement `RhymeLint` warnings: missing shared anchor/thread across realms, lyric text in prompt when influence is `off`, entropy physical-contact implication, resolution keywords. Warnings only
- [x] **SB-404** (S) Surface lint markers on Board chips and Elsewhere rows with text explanations
- [x] **SB-405** (M) Shuffle-5 stress-test view/action: any five scenes in a realm remain intelligible and non-linear; link offenders back to editors

**S4 status 2026-12-08 — COMPLETE:** elsewhere triptych row at ?view=triptych with three realm columns, percent-proportional cross-rendition alignment (honest fallback when durations differ), shared playhead following the first available realm audio, compact plate stacks, elsewhere/motif cue editing with PATCH-on-blur; RhymeLint warnings (shared_thread/lyric_leak/entropy_contact/resolution) surfaced on board chips, scene editor flags, and triptych columns; shuffle-5 stress view at ?shuffle=N with reshuffle. Also fixed: storyboard Stimulus controller was never registered (no audio playback/layers/drag ever ran) — now registered as triptych--storyboard-timeline with namespaced attributes. Full suite 115 runs/786 assertions.


## S5 completion notes (2026-12-08)

- SB-500/501: `Projection` recomputes from lane order per render (never stored, per D-8). Sequence strip on board view with per-scene blocks jumping to editors; approved/draft/missing visual states. Playback + shuffle already existed via scene editor / S4 board shuffle.
- SB-502: radio-break gaps **kept disabled in v1** per spec recommendation.
- SB-503: `Animatic::Exporter` — per-frame holds, slow push/pull via zoompan, audio mapping with fade in/out, intertitle overlay via drawtext. v1 transitions are cuts + end fades; dissolves deliberately deferred. `render_sequence` concatenates per-scene renders (silent-audio normalization for lane-missing songs; concat re-encodes to avoid timestamp gaps at seams).
- SB-504: DejaVu Serif Bold at `/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf` documented fallback; realm fonts are WOFF2 (unusable by ffmpeg/freetype), vendoring TTFs deferred.
- SB-505: `AnimaticExportJob` — JSON status file progress polling (no cable in VAMP), atomic re-render via tmp file + move. Export panel in scene editor with status/download/re-render.
- SB-506: acceptance smokes PASSED — single scene MP4 (the-gondolier, 5.0s h264) and 4-scene sequence MP4 (16s h264+aac, real soundtrack audio for lane-present songs). Intertitles render as silent-film wrapped centered cards (per-line drawtext). Visual inspection confirmed both.
- Frame semantic fixed along the way: `out_ms = nil` now honestly means "holds to end of soundtrack" (fallback 5s when audio missing) — previously produced zero-length segments that broke concat.
- Intertitle wrapping: long lines are wrapped at ~30 chars and rendered one drawtext per line so each line centers independently.

## S5 — Sequence and animatic export

- [x] **SB-500** (M) Implement `Projection`: Board + soundtrack → ordered frame timeline, recomputed from lane order; absolute times derived only
- [x] **SB-501** (M) Build Sequence view: soundtrack picker, current order timeline, scene/frame blocks, playback, shuffle-5, jump-to-editor behavior
- [x] **SB-502** (S) Decide/defer optional radio-break gaps. Recommendation: keep disabled in v1 until base projection/export is stable
- [x] **SB-503** (L) Implement `Animatic::Exporter`: still holds, cuts/dissolves/fades, slow push/pull, audio mapping, intertitle overlay, MP4 output under `public/storyboard/exports/`
- [x] **SB-504** (M) Resolve intertitle rendering for ffmpeg: vendored font file, approved fallback font, or transparent-PNG overlay pipeline. Document the decision
- [x] **SB-505** (M) Implement `AnimaticExportJob` with progress/status polling and safe re-render replacement semantics
- [x] **SB-506** (M) Render acceptance smokes: one scene MP4 and one 5-song shuffle MP4 with audio and intertitles; inspect duration, streams, size, and visual output

**S5 done when:** a scene and shuffle can be exported as MP4 animatics without manual ffmpeg intervention.


## S6 completion notes (2026-12-08)

- SB-600: `GET /trip/storyboard/:realm/frames.json?song_key=` — approved frames only, song-relative start/end ms, image URLs, intertitle cues with in/out, transition_in. Response includes fallback material (board key art URL, scene intertitle, scene presence flag).
- SB-601: fallback chain implemented in `storyboard_stage_controller.js`: approved active plate at playhead → first approved frame held → board key art + intertitle → styleset gradient with intertitle lettered.
- SB-602: radio player integration behind `?visuals=1` flag — "Elsewhere Lens" panel between grille and program log. Zero changes to audio transport; the stage only LISTENS to deck events (play/timeupdate/seeked) and resolves the playing item by matching deck src against lane payload items. Lane payloads gained a `realm` key via board linkage.
- SB-603: mid-song realm switch via M/B/E letter buttons — audio keeps playing, stage refetches same song_key from the other realm's endpoint, cross-fades at same song-relative ms. Cross-fade disabled under prefers-reduced-motion. Rendition-aware alignment is inherited from D-10 song-relative times.
- SB-604: integration tests cover approved-only serving, draft exclusion, imageless-approved exclusion, fallback material, cross-realm song-relative consistency, radio render with/without flag. Fixed order-dependent realm scoping bug in test helper along the way (for_song matches across ALL realms — every board has the same 17 songs).
- Route lives in engine.rb (not host config/routes) — required server restart pattern documented in earlier phases applies.

## S6 — Player hook

- [x] **SB-600** (S) Implement read-only `frames.json` contract: approved frames only, song-relative timings, image URLs, intertitle cues, transitions
- [x] **SB-601** (M) Implement fallback chain exactly: active approved plate at playhead → first approved frame → Board key art → styleset gradient/lettered intertitle
- [x] **SB-602** (M) Integrate radio/album player display behind a small feature flag or clearly isolated component; do not disturb existing audio transport behavior
- [x] **SB-603** (M) Implement mid-song realm switch preserving rendition-aware offset; cross-fade only when reduced-motion allows
- [x] **SB-604** (S) Integration tests for approved-only serving, fallback chain, and realm-switch offset behavior

**S6 done when:** playing a song can show approved storyboard imagery without exposing drafts/stubs as final art unless explicitly presented as held fallback in the editor context.

## Decisions log

| id | decision | status | date |
|---|---|---|---|
| SD-1 | `/trip/storyboard` is a first-class surface, not inside Lab | accepted pending operator veto | 2026-12-07 |
| SD-2 | Default aspect is 9:16, configurable per Board | accepted pending operator veto | 2026-12-07 |
| SD-3 | v1 video means ffmpeg animatic, not generative video | accepted pending operator veto | 2026-12-07 |
| SD-4 | Lyrics are structural/timing data regardless of prompt-influence setting | accepted from addendum | 2026-12-07 |
| SD-5 | Lyric influence is a Board/Scene dial defaulting `off` for the first three realms | accepted from addendum | 2026-12-07 |
| SD-6 | TimingSource is profiler-first; `Triptych::Section` and structural estimation are fallbacks | host-verified correction | 2026-12-07 |
| SD-7 | Use Darkroom `text_to_image`, not `image_generator` | host-verified correction | 2026-12-07 |
| SD-8 | Pending generation UI uses polling because ActionCable is not enabled in VAMP | host-verified correction | 2026-12-07 |
| SD-9 | Radio-break gaps in Sequence are optional/deferred, not core v1 | recommendation | 2026-12-07 |
| SD-10 | Changing the active plate on an approved Frame invalidates approval and returns the Frame to draft | accepted by operator | 2026-12-08 |
| SD-11 | v1 generation uses `flux-schnell` with 12 inference steps by default; the stock 4-step output is historically too weak | accepted by operator | 2026-12-08 |
| SD-12 | Reference-image/anchor iteration is experimental/deferred; v1 generation is text-only | accepted by operator | 2026-12-08 |
| SD-13 | Realm fonts may be vendored for ffmpeg intertitles if licensing permits; browser rendering uses realm web fonts | accepted by operator | 2026-12-08 |
| SD-14 | Incomplete lane soundtracks are surfaced as coverage warnings but do not block storyboard seeding | accepted by operator | 2026-12-08 |
| SD-15 | Generation default revised: flux-schnell @ 4 steps (12 impossible — provider hard cap); quality gated by canary review; flux-dev available if quality insufficient | accepted by operator | 2026-12-08 |

## Open operator questions

Resolved 2026-12-08 by operator review: activate-plate invalidates approval; first-three Boards only; `flux-schnell` is the default but with **12 inference steps** rather than its stock 4-step output; v1 is text-only with reference-image iteration deferred; vendored realm fonts are acceptable if licensing permits; missing lane soundtracks are surfaced as warnings without blocking seeding.
