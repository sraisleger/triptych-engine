---
type: tracker
name: med-absorption
title: MED Absorption & Integration Tracker
description: Partition of vendored MED (Studio Media Server) into Triptych-specific vs VAMP-general capability, with transition phases and decision points
date: 2026-11-05
status: in-progress-p0-p1-done
tags: [triptych, med, media, ingest, migration, vamp]
related: [WORK.md, SUMMARY.md]
---

# MED Absorption & Integration Tracker

Source analyzed: `vendor/MED/` — **now at VAMP root** (moved 2026-11-16 from `HQ/STUDIO/MED` + an engine-adjacent vendor copy; local, gitignored — **not in the repo**, ~12 GB incl. 11 GB of media + 530 MB venv + 45 MB proxy workspace). Engine config reaches it via `Triptych::Configuration::VENDOR_MED_ROOT`. This document is the plan; it supersedes `WORK.md` §4 for detail.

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

- **P0 — Freeze the contract. ✅ DONE 2026-11-06.** `vendor/MED/catalog.db` copied → `media/catalog.db` (engine-local, gitignored); rows wiped, schema kept (incl. `time_signature` migration). `Triptych.config.med_db_path` now defaults to it; live MED path preserved as `legacy_med_db_path` for selective backfill. Vendor is copy-only going forward — **no file moves out of `vendor/MED/`** (per user 2026-11-06); ports are rewrites under the engine.
- **P1 — Absorb ingest (Triptych). ✅ DONE (reshaped) 2026-11-06.** User replaced the feed-drop model with a curated `data/CATALOG/` tree (see §9). Ported as `Triptych::Ingest` under `app/services/triptych/ingest/`: `CatalogDb` (schema port), `Prober` (ffprobe+sha256 from classifier), `SunoIndex` (replaces `SunoImporter` — lookup-only title matching, no bulk clip import), `CatalogIngest` (folder-semantics walker). Runner: `scripts/ingest_catalog.rb` (flags: `--reset --no-suno --db --catalog --suno`). Feed-watcher dir model deferred — CATALOG is the intake; add a drop dir only if needed later.
- **P2 — Absorb analysis (Triptych).** Port the Ruby drivers of `beat_analyzer/` to engine scripts/jobs; Python sidecar stays Python (shell out). Order: `analyze`/`full_pipeline` → `backfill_time_sig` → `dedup` → `generate_tracksheets`. Wire its outputs into the fields the resolver/segmenter already read. **`analyze` done 2026-11-07:** `scripts/analyze_catalog.rb` ran 51/51 eligible files, 0 errors — 28/28 songs + 25/25 Vocal·Backing·Drums stems now `bpm_source='librosa'`. Resolver gate cleared. Remaining drivers (`backfill_time_sig`/`dedup`/`generate_tracksheets`) still to port.
- **P3 — Absorb Suno import (Triptych). ✅ DONE (reshaped) 2026-11-06.** Implemented as `SunoIndex` inside the ingest (title-normalized match → `suno_id` + `suno_*` metadata on entries + `suno.stem_match` for stem clips). All 18 songs matched (1 exact, 17 multi-candidate → best-by-plays); 15 stem clips linked. Original `suno_importer.rb` bulk-import dropped deliberately — importing 3,233 metadata-only clips would pollute the fresh catalog.
- **P4 — VAMP media layer (VAMP host — outline now, spec later).** When VAMP is in context: tiered-storage module (generalize `TYPE_DIRS` → kinds per ASSET_HUB doc), `catalog://`/etc. URI resolver as a `rez` handler, catalog REST surface if a second consumer appears, real waveform/peaks. *Outline-only until then.*
- **P5 — Retire MED.** Delete the vendor copy's runtime role; archive source to `.archive/` or keep the gitignored `vendor/MED` as reference. `catalog.db` stays owned by Triptych.

## 7. Open questions

1. ~~Does anything besides MED's process still **write** to `catalog.db`?~~ **Resolved 2026-11-06:** moot — Triptych now owns its own `media/catalog.db`; the live MED db is legacy-only (`legacy_med_db_path`).
2. `beat_analyzer/detect_sections.py` vs the engine's own segmenter — overlap or complement? (Triptych has a v2 segmenter already; likely the analyzer feeds *into* it rather than replacing it.)
3. ~~Is `pull_media_from_cold.rb`/`relink_master_paths.rb` (engine scripts with `/home/scott` paths) still current against the cold-tier layout?~~ **Partially resolved 2026-11-16:** both repointed `HQ/STUDIO/MED` → VAMP `vendor/MED` (`MED_DB` env override: `TRIPTYCH_LEGACY_MED_DB_PATH`). Cold-tier `DRIVE_ROOT=/media/scott/arcane` unchanged — correctness vs. the live drive layout still untested.
4. `proxy/react_listener_profiler` vs VAMP's own profiler systems — keep or archive? (Needs VAMP in context.)
5. `checkout`/`release` semantics — does anything today actually check files out, or is the flag dormant?

## 8. Decision points

- **D-MED-1:** catalog.db ownership — Triptych owns it outright (recommended) vs VAMP-level shared index Triptych reads. *Default: Triptych.*
- **D-MED-2:** tiered storage — port to VAMP now vs defer until disk pressure returns (the original motivation was the root FS at 100%). *Default: defer.*
- **D-MED-3:** `listener-profiler` React app — keep for VAMP profilers vs archive. *Default: archive pending evaluation.*
- **D-MED-4:** ~~media drop dir~~ → resolved by D-MED-5/6: engine-local `media/` holds catalog.db + analysis outputs; `data/CATALOG/` is the intake tree.
- **D-MED-5 — DECIDED 2026-11-06 (user):** **rebuild the catalog fresh** from `data/CATALOG/` rather than carrying the old ~1k-entry catalog forward. Old catalog stays in live MED; backfill top picks selectively later once genre/version gaps are visible (the ~10% worth keeping).
- **D-MED-6 — DECIDED 2026-11-06 (user):** new CATALOG conventions (replaces MED SONGS/STEMS/SPLITS guessing): `ALBUMS/<album>/<song>/` = release masters (album dirs w/o files = planned tracklists), `ALTS/<song>/` = all other versions, `STEMS/<song>/<N Role>.wav` = stems incl. former "splits". Revert is one find/replace away if it ever fights us.
- **D-MED-7 — DECIDED 2026-11-06 (user):** `vendor/MED/` is **copy-only** — ports are rewrites into the engine; nothing moves out of vendor except the one-time `catalog.db` handover. *Location updates 2026-11-16:* vendor copy → VAMP-root `vendor/MED/`; then runtime pieces **extracted into the engine** — `beat_analyzer/` (sidecar code) + `media/med_catalog_reference.db` (frozen legacy catalog). `vendor/MED` no longer a runtime dependency; media tree cleared for cold storage.

## 9. New catalog state (2026-11-06)

`media/catalog.db` built from `data/CATALOG/`:

- **118 entries:** 17 release masters (MEANTIME — the only album w/ files; other 3 albums are empty placeholders), 11 alts (`variant_of` → release; Outlandish has no release yet), 90 stems (`stem_of` → parent song, MED group names in `lineage.stem_type_group_name`).
- **Dedup:** 2 identical-file pairs merged (`metadata.duplicate_filenames`).
- **Suno:** all 18 songs matched; 15 stems matched to Suno stem clips. Confidence: `exact`/`multi`/`fuzzy` in `match_confidence`.
- **Caveats:** Contrition's stems are **mp3** (the rest are wav — worth a re-export). ~~`bpm`/`time_signature`/`transient_map_path` empty until P2~~ → **populated 2026-11-07** (51/51 eligible rows, see §6 P2).
- **MedSync adapted:** `metadata.song` → work archetype (folder names, no filename parsing), stem parent lookup **live catalog first** (`stem_from_id` → entry id or suno_id → current-gen take), then `suno_id || med_entry_id` fallback; stray stems re-homed by `file_path`. `capabilities.multitrack` set on stem sync. Old-MED row shapes still handled (cover_of/mashup_of, cohort dirs).
- **Suno dashboard (2026-11-07):** `Triptych::Suno::Library` (export query service: liked/unlocked filters, song-version grouping, playlists, genre coverage, snapshot+diff change tracking — snapshots at `media/suno_snapshots/`) + `Triptych::Suno::Report` + `SunoController` (`GET /trip/suno`, `/suno/playlists`, JSON `/suno/clips|songs|genres|clips/:id|diff`, `POST /suno/snapshot`). Liked-filter is the quality gate: **193 liked songs / 348 clips; 24 unlocked, 18 in catalog, 9 stemmed, 169 awaiting unlock.** Playlists: only 2 visible (clip-embedded metadata — no names; a dedicated playlists export would be needed for full tracking).

---
*Drafted 2026-11-05 from `vendor/MED` inspection. Updated 2026-11-06: P0/P1/P3 done, new catalog live. Updated 2026-11-16: P2 `analyze` done; MedSync ran in VAMP (28 takes/90 stems, stem-parentage fix); MED extracted into engine (`beat_analyzer/` + `media/med_catalog_reference.db`) — vendor copy severable. Next: backfill heuristic, remaining P2 drivers, section detection.*
