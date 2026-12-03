---
type: report
name: audio-pipeline-inventory
title: Audio Pipeline Inventory — VAMP, Triptych, MED (stash)
description: Inventory of every audio file processing/locating/analysis pipeline across VAMP, triptych-engine, sibling engines, and the stashed MED server, plus a draft spec outline for the v3 multi-source catalog rebuild
date: 2026-11-29
status: draft-for-review
version: triptych-engine @ v2-catalog-era, VAMP host dev
tags: [triptych, vamp, med, catalog, ingest, audio, inventory, spec-draft]
related: [../CHECKPOINT.md, ../HANDOFF.md, ../MED_TRACKER.md, ../CATALOG_ARCHITECTURE.md]
---

# Audio Pipeline Inventory + Draft Rebuild Spec

**Context for this document:** Suno's download policy changed (unlimited → ~20 songs/month), collapsing the catalog strategy from "many generations, pick sections" to "few perfect renders." Stems are being re-downloaded as mp3s; the catalog will be **rebuilt from scratch using only Suno V6 downloads**. The finished-works renders now live in `VAMP/public/catalog/` in the **Multiplex** format (TypeScript prototype from Google AIStudio). `data/CATALOG/` has already been removed from the engine. The goal: inventory before building, avoid a 10th overlapping organization scheme.

## Table of Contents

- [1. The big picture](#1-the-big-picture)
- [2. Inventory: intake & locating](#2-inventory-intake--locating)
- [3. Inventory: analysis pipelines](#3-inventory-analysis-pipelines)
- [4. Inventory: render/process pipelines](#4-inventory-renderprocess-pipelines)
- [5. Inventory: sibling engines (musicwall, studio, darkroom, scythe)](#5-inventory-sibling-engines)
- [6. Inventory: stashed MED](#6-inventory-stashed-med)
- [7. Duplication & dead-weight map](#7-duplication--dead-weight-map)
- [8. What the Multiplex format implies](#8-what-the-multiplex-format-implies)
- [9. Draft spec outline (v3 catalog) — REVIEW TARGET](#9-draft-spec-outline-v3-catalog--review-target)
- [10. Open questions for the user](#10-open-questions-for-the-user)

---

## 1. The big picture

There are **four historical generations** of catalog organization in play:

| Gen | Shape | Where | Status |
|---|---|---|---|
| Legacy MED | `catalog.db` (2,576 rows) + type-dir media tree (SONGS/STEMS/SPLITS…) | `/media/scott/stash2/MED/catalog.db` + frozen copy at engine `media/med_catalog_reference.db` | archived, backfill-only |
| Catalog v1 | `data/CATALOG/` = `ALBUMS/<album>/<song>/` + top-level `STEMS/<song>/` + `ALTS/` | engine (rebuilt 2026-11-06, 118 entries) | superseded |
| Catalog v2 | stems moved **inside** song folders: `ALBUMS/<ALBUM>/<song>/<master> + stems/` | engine (209 entries: 31 songs/178 stems) | **being abandoned** — `data/CATALOG/` deleted |
| Multiplex | `<N>-<Song>/<Song>-<variant>.mp3` numbered song folders + `0-PREVIEWS/preview-<n>.mp3` + `XYZ/` strays | `VAMP/public/catalog/` (347 MB, 15 songs) | **current target** — but intake-only so far, nothing in the engine reads it |

Plus the incoming **v3**: rebuild from Suno V6 downloads only, stems as mp3, multi-source/multi-format tolerant.

The core architectural tension the user named: every past scheme hardcoded **location + folder structure + naming**. What's needed is a **source-agnostic intake** that can pick up songs from multiple organizational formats.

## 2. Inventory: intake & locating

| Pipeline | Location | What it does | Status |
|---|---|---|---|
| **CatalogIngest** | `engines/triptych-engine/app/services/triptych/ingest/catalog_ingest.rb` | v2 folder-semantics walker: `ALBUMS/<album>/<song>/` masters + `<song>/stems/`, normalized song-slug registry, stem→parent binding, stub parents for masterless folders | ✅ working but **hardcoded to v2 layout** — the rigidity the user wants to escape |
| **CatalogDb** | `ingest/catalog_db.rb` | SQLite schema owner for `media/catalog.db` (`entries` + `relationships`) | ✅ working — the durable contract everything reads |
| **Prober** | `ingest/prober.rb` | ffprobe + sha256 wrapper (duration/format/sample_rate/bit_depth/hash) | ✅ working, format-agnostic — the reusable atom |
| **SunoIndex** | `ingest/suno_index.rb` | Title-normalized lookup against the Suno library export JSON; `suno_id` + match confidence + stem-clip linkage | ✅ working; depends on the 2026-11-06 export (pre-V6?) |
| `scripts/ingest_catalog.rb` | engine | Runner: `--reset --no-suno --db --catalog --suno` (~6 min full rebuild) | ✅ working |
| **MedSync** | `ingest/med_sync.rb` + `lib/tasks/triptych_sync.rake` | catalog.db → AR tables (`triptych_works/takes/stems`); dual-key stem parentage; multitrack flags | ⚠️ working but stale — v2 re-sync incomplete (17/31 takes) and about to be obsolete |
| **TracksetResolver** | `lib/triptych/divination/trackset_resolver.rb` | **direct SQL** on catalog.db: type/bpm_source/librosa/available/time_signature/bpm bounds/title/transient maps | ✅ working — the read-side contract consumer |
| `scripts/relink_master_paths.rb` | engine + stale copy in VAMP `scripts/` | Rewrites dead master_paths using the legacy MED db | 🟡 situational; stale duplicate in VAMP root |
| `scripts/pull_media_from_cold.rb` | engine + stale copy in VAMP `scripts/` | Pulls files back from cold tier `/media/scott/arcane` | 🟡 untested vs live cold drive |
| MED `uri_resolver.rb` | stash | `catalog://` `song://` `stem://` etc. → storage path | ❌ never ported; was slated for VAMP `rez` handler (P4) |
| MED `feed_processor.rb` / `infeed_processor.rb` | stash | Drop-dir watcher → classify → catalog → store | ❌ superseded by curated-tree ingest; note `infeed_processor.rb` was never even analyzed in MED_TRACKER |
| MED `classifier.rb` | stash | Content-based type classification (duration/spectrum/format → sample/loop/song/stem) + BPM estimate + ZIP stem-pack extraction | 🟡 partially ported (Prober took ffprobe/sha256); **the classification heuristics + ZIP handling were NOT ported** |
| MED `storage.rb` | stash | hot/cold tiered storage, `store_hot`/stash, device checks | ❌ deferred (D-MED-2) |

## 3. Inventory: analysis pipelines

| Pipeline | Location | What it does | Status |
|---|---|---|---|
| `scripts/analyze_catalog.rb` | engine | Ported driver: runs `analyze_one.py` (librosa) over eligible catalog rows → `bpm`/`bpm_source='librosa'`/`time_signature`/`transient_map_path` | ✅ working (system python3, no venv); last full run for v2: 79 rows |
| `beat_analyzer/analyze_one.py` + `analyzer.py` | engine | librosa beat/tempo analysis sidecar | ✅ working |
| `beat_analyzer/detect_sections.py` | engine | Section boundary detection → feeds `triptych_sections` via `SectionDetectJob` (`bin/rails triptych:detect_sections`) | ✅ exists; **1,566 takes pending** — never mass-run on the v2 generation |
| `beat_analyzer/batch_analyze.py` / `run_batch.sh` / `app.py` | engine | Batch/server variants of the analyzer | 🟡 redundant with analyze_catalog.rb |
| `beat_analyzer/backfill_time_sig.rb` | engine | Unported P2 driver — time-signature backfill | ⬜ not ported |
| `beat_analyzer/dedup.rb` | engine | Content-hash dedup (`metadata.dedup_status` consumed by resolver) | ⬜ not ported as runner (ingest does hash-dedup inline) |
| `beat_analyzer/generate_tracksheets.rb` | engine | Tracksheet generation | ⬜ not ported |
| `beat_analyzer/full_pipeline.rb` / `analyze_loop.rb` / `download_loop.rb` | engine | MED-era pipeline orchestration | 🟡 probably dead — MED-era path assumptions |
| `transient_align.py` / `align_transients.py` + `analysis/transient_aligner.rb` | engine | Transient alignment for seam quality | ✅ exists; consumed by seam scoring |
| `analysis/section_detector.rb` / `seam_scorer.rb` / `seam_matrix_builder.rb` | engine | Ruby-side analysis services (sections, seam quality matrix for splices) | ✅ working |
| `scripts/visual_fingerprint_umap.py` | engine + dup in VAMP `scripts/` | UMAP visual fingerprinting experiment | 🟡 experimental orphan |
| musicwall `BeatAnalysisJob` | `engines/musicwall/app/jobs/` | Separate beat-analysis job in musicwall | ⚠️ **duplicate capability** — investigate before any rebuild |
| scythe `tools/audio_analysis.rb` | `engines/scythe/lib/` | REAPER-integrated audio accessors: peaks/RMS/spectral centroid/LUFS/normalization over rendered tracks | ✅ different domain (DAW-in-the-loop) but overlaps waveform/peaks/LUFS |

## 4. Inventory: render/process pipelines

| Pipeline | Location | What it does | Status |
|---|---|---|---|
| `render/segmenter.rb` + `SegmentPumpJob` / `TakeRenderJob` | engine | ffmpeg segmentation of takes into HLS-ish segments (`segment_status` lifecycle: pending→ready) | ✅ working; 1,566 takes pending — mass-render never completed for v2 |
| `render/stem_mixer.rb` + `MixersController` | engine | ffmpeg multitrack stem mixing | ✅ exists; future value uncertain given mp3-stems rebuild |
| `render/bridge_renderer.rb` + `BridgeRenderJob` | engine | Renders transition bridges for seams | ✅ working (rake `triptych:render_bridge`) |
| `splice/scheduler.rb` + `SplicesController` | engine | Splice composition — the "compositional media player" core | ✅ working |
| `cuts/recorder.rb` / `cut_ribbon.rb` / `exporter.rb` + `CutsExportJob` | engine | Records live cut sessions, exports rendered cuts via ffmpeg | ✅ working — closest thing to "produce a finished render" in the engine |
| `scripts/render_v2_ready_takes.rb` | engine + dup in VAMP `scripts/` | Batch-renders all `segment_status='ready'` takes | ✅ working |
| `scripts/repair_v1_segments.rb` / `compare_init_segments.rb` / `diagnose_segment_gaps.rb` / `prototype_single_pass_segmenter.rb` | engine + dups in VAMP `scripts/` | HLS init-segment compatibility probes/repairs from the album-variants phases | 🟡 one-shot phase tooling, mostly exhausted |
| `scripts/transfer_album_version1.rb` / `verify_album_phase3/4.rb` / `seed_demo_album.rb` | engine + dups in VAMP `scripts/` | Album-variants phase scaffolding | 🟡 one-shot, mostly exhausted |
| `StreamsController` | engine | Serves segments straight off disk (range requests) | ✅ working — tied to master_path tree |
| musicwall `AudioCutter` + `MediaClient` + `ProcessCutsJob` | musicwall | ffmpeg cutting + MED HTTP API client | ⚠️ MediaClient **talks to the dead MED HTTP API** — definitely broken now |

## 5. Inventory: sibling engines

- **musicwall** — wall-of-media UI; `AudioCutter` (ffmpeg), `BeatAnalysisJob` (dup capability), `MediaClient` (**dead** — MED HTTP API consumer, MED is retired). Its docs (`handoff.md`, `PUNCHLIST.md`) predate the MED absorption.
- **studio** — SoundStage/SpinCycle/SonicArchitect prototype surfaces (the successors to MED's react prototypes); `sound_stage/clip_extractor.rb` uses ffmpeg for clip extraction; `lyrics_generator.rb`; mostly UI/front-end play.
- **darkroom** — generative media via OpenRouter (`tools/music_generator.rb`, `transcriber.rb`, `text_to_speech.rb`); generation/transcription, **not file-pipeline** — no overlap with catalog ingest.
- **scythe** — REAPER MCP integration; audio analysis tools are DAW-in-the-loop (live project accessors), different domain.

## 6. Inventory: stashed MED

`/media/scott/stash2/MED` (14 GB) + `/media/scott/stash2/CATALOG` (8.5 GB — the old intake tree incl. album skeletons 2ND LINE/HIGH WAY/SO LO/MEAN TIMES and stem zips).

| Piece | Notes |
|---|---|
| `catalog.db` + backup | Live legacy DB — the engine already has a frozen copy (`med_catalog_reference.db`); stash copy is redundant but harmless on cheap disk |
| `config/classifier.rb` | **The one thing never fully ported** — content-based classification heuristics, ZIP stem-pack extraction. Candidate for porting into v3 intake since multi-format tolerance is now the goal |
| `config/infeed_processor.rb` | Never analyzed even in MED_TRACKER — check before assuming feed_processor is the whole story |
| `config/storage.rb` tiering | Deferred decision D-MED-2; stash2 itself is now the de-facto cold tier |
| `bin/batch_analyze.rb`, `bin/offload_to_cold.rb`, `scripts/rebase_catalog_paths.rb` | MED-era ops, dead |
| `beat_analyzer/` in stash | **Subset** of the engine copy — engine has everything except MED's `cache/` dir. Nothing to recover |
| `media/` + `catalog/media/` + `transient_maps` | 11+ GB of legacy audio + analysis outputs — the backfill source pool |

## 7. Duplication & dead-weight map

**Kill/ignore list (confident):**
- VAMP-root `scripts/` — every file is a stale duplicate of an engine script (`compare_init_segments`, `diagnose_segment_gaps`, `prototype_single_pass_segmenter`, `pull_media_from_cold`, `relink_master_paths`, `render_v2_ready_takes`, `repair_v1_segments`, `seed_demo_album`, `smoke_musicwall`, `strip_console_noise`, `transfer_album_version1`, `verify_album_phase3/4`, `visual_fingerprint_umap.py`). The engine copies are canonical.
- `.windsurf/scripts/` stale copies (gitignored, flagged since 11-16).
- musicwall `MediaClient` — dead API consumer.
- `beat_analyzer/full_pipeline.rb`, `analyze_loop.rb`, `download_loop.rb` — MED-era orchestration.
- 1,206 legacy takes in `triptych_takes` with dead `HQ/STUDIO/MED` master_paths.

**Duplication to resolve in the rebuild:**
- Beat analysis exists in three places: engine `analyze_catalog.rb` (librosa sidecar), musicwall `BeatAnalysisJob`, MED `batch_analyze` (dead). Consolidate on the engine one.
- Waveform/peaks exist in three places: scythe (DAW domain), studio SpinCycle (UI), cuts views. No canonical implementation — MED's was placeholder.
- ffmpeg invocation is spread across `ffmpeg_helper.rb` (with retry/timeout logic — the most mature), `segmenter`, `stem_mixer`, `bridge_renderer`, `cuts/exporter`, `prober`, musicwall `audio_cutter`, studio `clip_extractor`. `ffmpeg_helper` should become the single shell-out layer.

## 8. What the Multiplex format implies

From `VAMP/public/catalog/`:

```
0-PREVIEWS/preview-<n>.mp3        ← album-style teaser, index n ↔ collection
<N>-<SongTitle>/<Title>-<v>.mp3   ← numbered song folders; -1/-2/-3 = variation within a "collection"
XYZ/                              ← strays/unsorted (incl. multi-variant Outlandish, 100 Years, LARPing)
```

Key properties vs. the engine's current model:
1. **Variants are first-class** — up to 9 per song, suffix-indexed. The engine has `album_variants`/`AlbumVariant` models from the album-variants phase, but catalog.db/ingest has no notion of variant membership.
2. **The number prefix is an ordering/collection key**, not part of the title.
3. **Previews are decoupled audio** (instrumental teasers) associated to collections by index — no analog in the engine at all.
4. `public/` means Rails serves them as static files — currently zero engine involvement. No catalog.db rows, no analysis, no takes.
5. mp3 throughout — matches the Suno-V6/mp3-stems future, so the wav assumption in ingest v2 (best-format master preference) needs relaxing.

## 9. Draft spec outline (v3 catalog) — REVIEW TARGET

**This is a draft skeleton, not a build spec. User adjusts; final spec written next iteration and handed to a fresh session.**

### 9.1 Core principle: source adapters, not folder laws

Replace "the catalog lives at X in layout Y" with a **registry of intake sources**, each declaring a small adapter:

```
Source = {
  root:  path,
  adapter: :multiplex | :albums_v2 | :alts | :loose | :suno_export,
  role:  :release | :alt | :stem_pack | :preview | :archive,
  enabled: bool
}
```

Each adapter answers three questions per file: **what song is this? what role (master/variant/stem/preview)? what collection/album?** Everything downstream (probing, hashing, suno-matching, catalog.db rows) is source-agnostic and already exists.

- Candidate sources at rebuild time: `public/catalog/` (multiplex), the incoming V6 stem downloads (flat mp3 stem packs?), selected backfill from stash2.
- `catalog.db` schema survives mostly intact — it was never the problem; the folder-semantics walker was. Likely additions: `variant_index`, `collection`, maybe `role` formalization.

### 9.2 Intake pipeline stages (all exist, need rewiring)

1. **Discover** — adapter walks its source, emits candidate files with parsed metadata (song, variant, role).
2. **Probe** — existing `Prober` (ffprobe/sha256). Unchanged.
3. **Classify** — port the still-unported MED `classifier.rb` heuristics as a fallback when adapter parsing is ambiguous (esp. for `XYZ/` loose files and future drop-ins). Include the ZIP stem-pack extraction if stems arrive zipped (stash2 CATALOG has `* Stems.zip` precedents).
4. **Match** — `SunoIndex` against a **fresh V6-era export** (need new export JSON).
5. **Catalog** — write to a fresh `media/catalog.db` (v3 generation; archive the v2 db file).
6. **Sync** — MedSync into AR tables. Decision needed: prune the 1,607 legacy rows first (recommended — they're inert and 1,206 are dead-pathed).

### 9.3 Analysis & downstream (decoupled, run as needed)

- `analyze_catalog.rb` re-run per ingest (librosa gate for the resolver). Cost scales with catalog size; fine at V6 scale (~20 songs/month).
- Section detection + segment rendering: decide whether these still earn their keep **per song** rather than mass-running. Under the new scarcity model, per-song curation is affordable — the mass-pipeline era assumptions (1,500+ takes) are gone.
- Stems: mp3s are fine for playback mixing but lossy for the splice/bridge pipeline. Decision needed on whether stem_mixer/bridge rendering still target stems at all.

### 9.4 Playback/serving split

- **Finished renders** (public/catalog) → static serving; the Multiplex prototype consumes them directly. Engine involvement optional: catalog rows give you search/analysis/association even for statically-served files.
- **Compositional playback** (splice/cuts/streams) → remains engine territory, operating on cataloged takes.
- Open: does the v3 player work need a JSON manifest endpoint the Multiplex frontend can consume (songs→variants→previews), or does Multiplex scan static dirs itself?

### 9.5 Cleanup bundled with the rebuild

- Delete VAMP-root `scripts/` stale duplicates; delete `.windsurf/scripts` strays.
- Prune legacy takes/stems/sections or park them behind a generation flag.
- musicwall `MediaClient` deletion or rewiring decision.
- Consolidate ffmpeg shell-outs on `Triptych::FfmpegHelper`.

### 9.6 Explicit non-goals (draft)

- No resurrection of MED's HTTP API or tiered storage (stash2 + cheap disk mooted it).
- No bulk import of the 3,233-clip Suno export (rejected once already — D-MED-era).
- No stems-zip pipeline unless V6 actually delivers zips.
- Backfill from `med_catalog_reference.db` deferred indefinitely per user.

## 10. Open questions for the user

1. **Multiplex variants ↔ engine model:** is a "variant" the same thing as what the engine calls a take? Or should variants map to the existing `album_variants` machinery?
Yes there's kind of an overlap in terminology here, albums are collections of similar variants of works that are based on a work 
2. **Collections:** the number prefix = one "collection/album" per number across songs, or per-song ordering? (i.e. is `5-Suckerpunch/Suckerpunch-2.mp3` variant 2 of collection 5, or is 5 just the song's track number?) — need the Multiplex app's actual reading logic.
3. **Where do V6 downloads land?** A flat download dir? Pre-sorted? This defines the highest-priority adapter.
4. **Stems in v3:** keep cataloging them as first-class rows, or treat as optional attachments to their parent song?
5. **Section detection/segment rendering:** keep the pipeline but run it per-song on demand, or drop it until the player needs it?
6. **Is the Multiplex TypeScript app in this repo or elsewhere?** (not found in VAMP tree) — and is it the intended playback frontend, or a reference design?
7. **`0-PREVIEWS` mapping:** confirm preview index ↔ collection index (not song index)?
8. **Legacy AR rows:** prune outright, or soft-archive behind a generation/scoped-out flag?

---
*Compiled 2026-11-29 from live inspection of VAMP, triptych-engine, sibling engines, and /media/scott/stash2. Draft — awaiting user markup before final spec.*
