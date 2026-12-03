---
type: handoff
name: triptych-vamp-handoff
title: Session Handoff — Triptych engine → VAMP app
description: Where things stand after catalog rebuild + Suno dashboard, and what to pick up next in the VAMP host app
date: 2026-11-07
status: active
tags: [triptych, vamp, med, handoff, catalog, suno]
related: [WORK.md, MED_TRACKER.md, SUMMARY.md]
---

# Handoff — Triptych engine → VAMP app

**Read first:** `WORK.md` (architecture spec + open decisions D1/D3/D5/D6/D7) and `MED_TRACKER.md` (MED partition, phases P0–P5, decisions D-MED-1..7, current catalog state §9). This doc is only the delta — where the last session ended and what "next in VAMP" looks like.

## Current state (2026-11-17)

- **Catalog layout v2:** `data/CATALOG/` is now `ALBUMS/<ALBUM>/<song>/<master> + stems/` — stems live **inside each song folder** (was top-level `STEMS/<song>/`). Three album skeletons exist (`MEANTIME` populated; `BLIND LOVE ATHEIST` + `ENTROPY & ATROPHY` mostly tracklist placeholders). `ALTS/<song>/` holds loose alt mp3s (no stems). `scripts/merge_stems.rb` performs the old→new reorg; reusable per album.
- **Ingest updated for v2:** `Triptych::Ingest::CatalogIngest` walks `<song>/stems/` per album folder (stems parent to that folder's best-format master, else a stub), keeps the legacy top-level `STEMS/` walker as a no-op-if-absent fallback, skips `stems`-named dirs at song level (a stray `MEANTIME/STEMS/` with loose files had been ingesting as a fake song), and keys the song registry on a normalized slug so `Absolution`/`absolution`/`ALTS` variants unify.
- **New catalog live:** `media/catalog.db` — 209 entries: 31 songs / 178 stems (grew — user added BLA + more MEANTIME stem packs). Rebuild anytime: `ruby scripts/ingest_catalog.rb --reset` (~6 min). Beat analysis re-run needed after each `--reset` (bpm_source resets to tag/nil): `ruby scripts/analyze_catalog.rb` (~79 files eligible).
- **(Prior state 2026-11-16):** Suno dashboard + query API at `/trip/suno`; config repointed to engine-local `media/catalog.db` with `legacy_med_db_path` as backfill source; MED moved to VAMP-root `vendor/MED/` (copy-only, no runtime dep); 51 librosa analyses done pre-rebuild.

## Prior detail (2026-11-16)
- **Config repointed:** `Triptych.config.med_db_path` → engine-local `media/catalog.db`; live MED db preserved as `legacy_med_db_path` (selective backfill source later). `sqlite3` is now a declared gemspec dep (was undeclared before — host app was providing it implicitly).
- **Suno dashboard + query API done:** `GET /trip/suno` checklist (193 liked songs: 24 unlocked, 18 in catalog, 9 stemmed, 169 awaiting unlock), `/trip/suno/playlists`, JSON endpoints (`/suno/clips?song=&liked=1&tag=&q=`, `/suno/songs`, `/suno/genres`, `/suno/diff`), `POST /trip/suno/snapshot` records state for export-to-export diffing.
- **Beat analysis (P2) DONE:** all 51 eligible files analyzed, 0 errors — 28/28 songs + 25/25 Vocal·Backing·Drums stems now `bpm_source='librosa'` (other stem groups intentionally skipped per upstream design). `bpm`/`time_signature`/`transient_map_path` populated; transient maps in `media/analysis/transient_maps/`. Log: `media/analysis/analyze_run.log`. **Resolver gate cleared.**
- **MED moved (2026-11-16):** implementation went to **VAMP-root `vendor/MED/`** (was `HQ/STUDIO/MED`), then the two runtime pieces were **extracted into the engine** — `beat_analyzer/` (python sidecar, code only; venv/cache/__pycache__ left in vendor) and `media/med_catalog_reference.db` (frozen 2,576-row legacy catalog, copy of vendor's). `config.rb` defaults now point at both engine-local locations; `VENDOR_MED_ROOT` removed. **`vendor/MED` is no longer a runtime dependency — safe to move to cold storage.** `pull_media_from_cold.rb`/`relink_master_paths.rb` `MED_DB` defaults → the reference db (`TRIPTYCH_LEGACY_MED_DB_PATH` override); pull `DEST_ROOT` now env-overridable (`TRIPTYCH_PULL_DEST_ROOT`, default `media/cold_pull`). Stale duplicates in `.windsurf/scripts/` untouched (gitignored).

## Next steps in VAMP (pick up here)

1. ~~**Verify analysis finished**~~ — **DONE** once for catalog-v1; **re-run in progress 2026-11-17** for the v2 rebuild (`analyze_catalog.rb`, 79 eligible files — was needed because `--reset` clears `bpm_source` and stems grew 90→178).
2. **Re-run MedSync in the host** — REQUIRED again: catalog.db is a fresh generation (new entry ids, new file paths under `ALBUMS/<ALBUM>/<song>/stems/`). `med_sync.rb`'s dual-key parentage (entry id or suno_id) handles the regeneration. Expect ~31 takes + 178 stems; watch `stems_parent_missing` for the stub-parented BLA stems.
3. ~~**Smoke the resolver**~~ — **DONE.** 28 tracksets resolve (26× 4/4, 2× 6/8, 9 with vocal stems). Re-smoke after MedSync — stem count nearly doubled.
4. ~~**Mount + browse the dashboard**~~ — **DONE.** `/trip/suno`, `/suno/playlists`, JSON API all 200 in VAMP dev.
5. **Decide the ~10% backfill rule** — `legacy_med_db_path` → `media/med_catalog_reference.db` (2,576 frozen legacy entries). The user wants top picks only; needs a selection heuristic (suno liked + unlocked + genre gaps — the `/suno` dashboard data is the input).
6. **Port remaining P2 drivers** — `backfill_time_sig.rb`, `dedup.rb`, `generate_tracksheets.rb` (now in `beat_analyzer/`; `analyze` ported as `analyze_catalog.rb`).
7. **Run section detection** — `bin/rails triptych:detect_sections` (job: `SectionDetectJob`) fills `triptych_sections` via `detect_sections.py`; 1,538 takes are `segment_status='pending'` (incl. all 28 new takes).

## Gotchas

- **Playlist names aren't in the export** — only clip-embedded `playlist_id`/`playlist_clip_ids` (2 playlists, 96 clips). Full playlist tracking needs a separate Suno playlists export.
- **`ALBUMS/MEANTIME/STEMS/` leftovers** — 2 loose master files (`100 years on the shore.mp3`, `Are We LARPing__.wav`) still sit in the old stems dir. The ingest skips `stems`-named dirs, so they're harmless, but relocate + remove the dir when convenient.
- **Song-name case drifts** — album dir `Absolution` vs alts dir `absolution` — normalized-key registry handles it, but `metadata.song` keeps each folder's own casing; downstream SQL on `metadata.song` is case-sensitive.
- **BLA `Next Move's On You` stems parent to a stub** — folder has stems but no master yet; stub carries `file_path NULL` so MedSync skips the parent row but stems still resolve lineage.
- **Contrition stems are mp3** (only mp3 stem pack) — re-export to wav when convenient.
- **Stems analyzed selectively** — only Vocals/Backing_Vocals/Drums groups get librosa passes (per upstream design); other stems inherit section markers from parents.
- **`vendor/MED/` is copy-only** — at **VAMP root** (not engine-local); ports are rewrites; nothing moves out (D-MED-7).
- **Non-Rails-safe services:** `Triptych::Suno::Library`, `Suno::Report`, `Ingest::*` use zero ActiveSupport — they run under plain `ruby` (see `scripts/smoke_suno.rb`). Keep it that way.
- **Suno::Library normalization** lives at `Triptych::Suno::Library.song_slug` — similar to `SunoIndex#normalize` but independent; if matching quality needs tuning, tune both or unify.

## New files this session

| File | Role |
|---|---|
| `app/services/triptych/ingest/{catalog_db,prober,suno_index,catalog_ingest}.rb` | P1 ingest port (schema, ffprobe, Suno matching, CATALOG walker) |
| `app/services/triptych/suno/{library,report}.rb` | Export query service + dashboard rollup |
| `app/controllers/triptych/suno_controller.rb` | Dashboard + JSON API |
| `app/components/triptych/views/{suno,suno_playlists}.rb` | Phlex views |
| `scripts/{ingest_catalog,analyze_catalog,smoke_suno}.rb` | Rebuild, analyze, smoke-test runners |
| `lib/triptych/engine.rb` | Suno routes added (lines ~105-113) |
| `triptych.gemspec` | `sqlite3 >= 2.0` dep added |
| `lib/triptych/config.rb` | engine-local paths + `legacy_med_db_path`, `suno_export_path` |
| `app/services/triptych/ingest/med_sync.rb` | `metadata.song` archetypes, dual-key stem parentage, multitrack flag |

## Key paths

- Catalog DB: `media/catalog.db` (gitignored) · Source: `data/CATALOG/` (ALBUMS/ALTS/STEMS)
- Suno export: `data/suno-explorer-full-backup-2026-11-06.json` (3,233 clips, 348 liked)
- Snapshots: `media/suno_snapshots/` · Transient maps: `media/analysis/transient_maps/`
- Legacy MED db: `media/med_catalog_reference.db` (frozen copy, engine-local) · Python sidecar: `beat_analyzer/` (engine-local, system python3)

## Remaining phases (from MED_TRACKER §6)

- **P2** — analysis: **librosa pass DONE 2026-11-07**; `backfill_time_sig`/`dedup`/`generate_tracksheets` drivers still to port
- **P4** — VAMP media layer (tiered storage, `catalog://` URIs via `rez`, REST surface) — outline only
- **P5** — retire MED
