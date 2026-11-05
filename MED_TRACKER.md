---
type: tracker
name: med-absorption
title: MED Absorption & Integration Tracker
description: Partition of vendored MED (Studio Media Server) into Triptych-specific vs VAMP-general capability, with transition phases and decision points
date: 2026-11-05
status: spec-finalized-pending-decision
tags: [triptych, med, media, ingest, migration, vamp]
related: [WORK.md, SUMMARY.md]
---

# MED Absorption & Integration Tracker

Source analyzed: `vendor/MED/` (local copy, gitignored — **not in the repo**, ~12 GB incl. 11 GB of media + 530 MB venv + 45 MB proxy workspace). This document is the plan; it supersedes `WORK.md` §4 for detail.

## Table of Contents

- [1. What MED actually is (measured)](#1-what-med-actually-is-measured)
- [2. How Triptych uses MED today](#2-how-triptych-uses-med-today)
- [3. The partition](#3-the-partition)
- [4. Prior architecture context](#4-prior-architecture-context)
- [5. The 4-server picture](#5-the-4-server-picture)
- [6. Transition plan](#6-transition-plan)
- [7. Open questions](#7-open-questions)
- [8. Decision points](#8-decision-points)

---

## 1. What MED actually is (measured)

A standalone **Itsi/Ruby media server** on port 3001 (README says 3001; the ASSET_HUB doc notes a move to 3008). Not Rails. No other apps depend on it — Triptych is the only live consumer, and even that is through the SQLite file, not the HTTP API.

| Piece | File(s) | What it does |
|---|---|---|
| Server entry | `Itsi.rb` | Itsi routes + static assets + `/react/*` mounts + feed watcher |
| **Catalog index** | `config/database.rb`, `catalog.db` | SQLite `entries` + `relationships` — the schema Triptych reads |
| **Classifier** | `config/classifier.rb` | Content-based audio classification: duration → type (sample/loop/song/stem), format → mastered vs raw, spectrum → song vs stem, BPM estimate, ZIP stem-pack extraction |
| **Tiered storage** | `config/storage.rb` | hot (`catalog/media/`) ↔ cold (`/media/scott/arcane/HQ/MEDIA`) offload/retrieve, type-dir layout, `store_hot`/`stash`, tier availability w/ device checks |
| **Feed watcher** | `config/feed_processor.rb`, `feed/` | Drop a file → classify → catalog → store, or → stash for review; dedup-merge metadata into existing entries |
| **Suno importer** | `config/suno_importer.rb` | Suno library JSON export → catalog entries (metadata-only), `scan_and_match` to pair downloaded audio with entries; BPM flagged as prompt-derived not audio-derived |
| **URI resolver** | `config/uri_resolver.rb` | `catalog://` `song://` `stem://` `sample://` `loop://` `take://` `audio://` → storage path |
| **API controllers** | `config/controllers.rb` | MediaController (process/waveform/peaks/beat_analysis — waveform+peaks are placeholders), CatalogController, StorageController, SunoController, ResolveController, ProcessingState job tracking |
| **Analysis sidecar** | `beat_analyzer/` | Python: `batch_analyze.py`, `detect_sections.py`, `align_transients.py`/`transient_align.py`, `analyze_one.py`; Ruby drivers (`analyze_loop.rb`, `dedup.rb`, `backfill_time_sig.rb`, `full_pipeline.rb`, `generate_tracksheets.rb`); doc `beat-detection-python.md` |
| Deprecated | `config/catalog.rb` | Old filesystem catalog — explicitly deprecated in its own header |
| React prototypes | `react/*` (via Itsi mounts), `proxy/triptych/` | triptych-player, soundstage, sonic-architect, spincycle, listener-profiler — prototype frontends |
| Prior planning | `proxy/*.md` | `ASSET_HUB_ARCHITECTURE.md` (1,118-line design doc for MED as multi-app shared asset hub), `ANALYSIS.md` (Vybz!), `WORK.md`/`README.md`/`MED_WORKPLAN` (player worklog), `catalog (1).db` dup |

## 2. How Triptych uses MED today

All through **`catalog.db` + the file tree**, never through MED's HTTP API:

- `lib/tasks/triptych_sync.rake` → `MedSync` reads `catalog.db` and upserts `triptych_works` / `triptych_takes` / `triptych_stems` (+ style cohorts).
- `Triptych::Divination::TracksetResolver` runs **direct SQL** against `catalog.db` (`entries`: `type IN (song,cover,remix,mashup)`, `bpm_source='librosa'`, `available=1`, `file_path`, vocal-stem lineage JSON, `time_signature`, `bpm` bounds, `title LIKE`, `transient_map_path` for post-query energy).
- `Take#master_path` → local files under the MED `catalog/media/` tree; `StreamsController` serves segments straight off disk.
- MED-3 punchlist item: "reconciler" = exactly what feed_processor + classifier do.

**So:** Triptych already treats MED as "a SQLite schema + a directory + an ingest pipeline." The HTTP layer, Itsi server, and React apps are dead weight for our purposes.

## 3. The partition

### 3a. Triptych-specific (absorb into the engine)

| Item | From | To | Effort |
|---|---|---|---|
| **catalog.db contract** | `config/database.rb` schema | Keep as-is — MedSync + TracksetResolver already consume it; the DB file becomes Triptych's ingest source of truth | ~0 (already done) |
| **Ingest pipeline** | `feed_processor.rb` + `classifier.rb` | `lib/triptych/ingest/` (or engine rake tasks): watch/poll drop dir → classify → store → catalog.db; stash for review. This *is* the MED-3 reconciler | ~1–2 days port + adapt to engine paths |
| **Suno importer** | `suno_importer.rb` | `Triptych::Ingest::SunoImporter` — library export + scan_and_match; populates the catalog the engine consumes | ~0.5–1 day |
| **Beat/analysis pipeline** | `beat_analyzer/` | Python stays a sidecar; port the Ruby drivers to engine scripts/jobs (`analyze`, `backfill_time_sig`, `dedup`, `full_pipeline`, `generate_tracksheets`) — feeds `bpm`/`time_signature`/`transient_map_path`/`sections` the resolver + segmenter need | ~1–2 days (incl. wiring to the existing v2 segmenter) |
| **dedup** | `beat_analyzer/dedup.rb` | same package — `metadata.dedup_status` is already read by TracksetResolver | incl. above |

### 3b. VAMP-general (to the VAMP host — not the engine)

| Item | From | Notes |
|---|---|---|
| **Tiered storage** (hot/cold/midway offload, checkout/release, stash) | `config/storage.rb` | Any VAMP engine could want cheap-disk lifecycle mgmt. Currently audio-only (`TYPE_DIRS`); the ASSET_HUB doc already mapped the multi-kind generalization (AUDIO/CODE/DOCS/IMG/PKG/VID). Port as a VAMP-level lib/service when VAMP is in context — or skip if disk stays cheap. |
| **URI resolver** (`catalog://`, `song://`, `stem://`, …) | `config/uri_resolver.rb` | VAMP-wide media addressing; natural fit for the `rez` gem (Rez.register_handler pattern, same as Subtext uses). |
| **Catalog REST API** | `controllers.rb` (Catalog/Storage/Media/Resolve) | VAMP-level media browsing/search/status for other engines. Only needed once a second consumer exists. |
| **Static asset serving** (auto-index + range requests) | Itsi `static_assets` | VAMP's media-serving layer; Rails can do this natively for local files. |
| **Waveform/peaks** | controllers (placeholder) | Real implementation lives in VAMP's display layer; MED's stubs are placeholders anyway. |
| **ProcessingState job tracking** | controllers | A pattern, not a port — VAMP has job infra already. |

### 3c. Drop / archive (do not port)

- `config/catalog.rb` — deprecated in its own header.
- All `react/*` prototypes + `proxy/triptych/` (superseded by the engine's Phlex surfaces); **possible exception**: `listener-profiler` — evaluate against VAMP's own profiler systems before trashing it.
- `index.html`, `.itsi.pid`, `venv/`, `__pycache__/`, `catalog.db.backup-*`, `media/` + `feed/` shells.
- Placeholder waveform/peaks generators.
- `proxy/` planning docs — **keep locally** (see §4); they live in the gitignored vendor copy anyway.

## 4. Prior architecture context

`vendor/MED/proxy/ASSET_HUB_ARCHITECTURE.md` (2026-08-21, 1,118 lines, by me) is a finished design doc for MED as a **shared asset hub for VAMP + CORE apps** (it references a `DZ` app sharing VAMP's musicwall engine, WB's `Binders::Catalog`, WL's namespace nodes). Key points it establishes:

- MED's catalog is media-asset-specific — distinct from "catalog" UI concepts in WB/WL. Naming must stay explicit.
- Storage layer was audio-only; multi-kind (`AUDIO/CODE/DOCS/IMG/PKG/VID`) generalization was designed but never built.
- Cold tier is `/media/scott/arcane` ext4; hot `/` was at 100% capacity (1.4G free) — disk pressure was the original motivation for tiering.
- The user's own `HQ/MEDIA/{AUDIO,CODE,DOCS,IMG,PKG,VID}` layout maps the intended kind-dimension.

**Why it matters now:** the hub vision assumed multiple consuming apps. With the new 4-server landscape (§5), VAMP *is* the media slot — so the hub's "serving many apps" premise mostly collapses into "VAMP owns media." Keep the doc as reference for the VAMP-general port (§3b).

## 5. The 4-server picture

| Server | Role | MED relationship |
|---|---|---|
| **WL** (WhiteLabel) | Codebase/AST analysis, workflows, generation | none |
| **WB** (Writebook) | Text content: books, docs, wiki, publishing | Blish publishes to it |
| **VAMP** | Audio/music/media — engines, profilers, libraries; Triptych is the largest part | **MED's entire role collapses into this slot** |
| **MED** | Media/asset hub | The question this doc answers |

**Verdict:** in the 4-server landscape VAMP already *is* the media server, so MED doesn't earn a standalone slot. Absorb its audio-catalog machinery into Triptych (§3a) and its asset-tier/URI/catalog-API machinery into VAMP's media layer (§3b — specced as outline until VAMP is in context). The MED process then retires.

## 6. Transition plan

Each phase is independently shippable; do not start P1 until after the new repo's initial commit lands.

- **P0 — Freeze the contract (do first).** Confirm nothing outside MED writes to `catalog.db`; Triptych continues read-only consumption via `Triptych.config.med_db_path`. Stop running the MED process. ✱ No code changes — just verify the sync task still works against the static DB.
- **P1 — Absorb ingest (Triptych).** Port `classifier.rb` + `feed_processor.rb` → `Triptych::Ingest` (drop dir → classify → `store_hot` → catalog.db insert; stash on unclassified). Add rake task `triptych:media:feed` (or `triptych:media:ingest`). Keep `catalog.db` + `catalog/media/` where they are — `master_path`s stay valid. *Est. ~1–2 days.*
- **P2 — Absorb analysis (Triptych).** Port the Ruby drivers of `beat_analyzer/` to engine scripts/jobs; Python sidecar stays Python (shell out). Order: `analyze`/`full_pipeline` → `backfill_time_sig` → `dedup` → `generate_tracksheets`. Wire its outputs into the fields the resolver/segmenter already read. *Est. ~1–2 days.*
- **P3 — Absorb Suno import (Triptych).** Port `suno_importer.rb` → `Triptych::Ingest::SunoImporter` (+ rake task `triptych:media:import_suno`). *Est. ~0.5–1 day.*
- **P4 — VAMP media layer (VAMP host — outline now, spec later).** When VAMP is in context: tiered-storage module (generalize `TYPE_DIRS` → kinds per ASSET_HUB doc), `catalog://`/etc. URI resolver as a `rez` handler, catalog REST surface if a second consumer appears, real waveform/peaks. *Outline-only until then.*
- **P5 — Retire MED.** Delete the vendor copy's runtime role; archive source to `.archive/` or keep the gitignored `vendor/MED` as reference. `catalog.db` stays owned by Triptych.

## 7. Open questions

1. Does anything besides MED's process still **write** to `catalog.db` (scripts, other apps)? (Verify in P0.)
2. `beat_analyzer/detect_sections.py` vs the engine's own segmenter — overlap or complement? (Triptych has a v2 segmenter already; likely the analyzer feeds *into* it rather than replacing it.)
3. Is `pull_media_from_cold.rb`/`relink_master_paths.rb` (engine scripts with `/home/scott` paths) still current against the cold-tier layout?
4. `proxy/react_listener_profiler` vs VAMP's own profiler systems — keep or archive? (Needs VAMP in context.)
5. `checkout`/`release` semantics — does anything today actually check files out, or is the flag dormant?

## 8. Decision points

- **D-MED-1:** catalog.db ownership — Triptych owns it outright (recommended) vs VAMP-level shared index Triptych reads. *Default: Triptych.*
- **D-MED-2:** tiered storage — port to VAMP now vs defer until disk pressure returns (the original motivation was the root FS at 100%). *Default: defer.*
- **D-MED-3:** `listener-profiler` React app — keep for VAMP profilers vs archive. *Default: archive pending evaluation.*
- **D-MED-4:** media drop dir location for the new ingest — `vendor/MED/catalog/media/` (status quo) vs engine-local `media/` folder (as previously recommended in SUMMARY/WORK). *Default: status quo, engine `media/` as the new-material landing zone.*

---
*Drafted by Cascade 2026-11-05 from `vendor/MED` inspection. Awaiting new-repo commit → start P0.*
