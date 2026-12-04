---
type: checkpoint
name: triptych-checkpoint-2026-11-16
title: Checkpoint — engine is self-contained; MED severed; VAMP integration verified
date: 2026-11-16
status: current
tags: [triptych, checkpoint, handoff, med, catalog, medsync]
related: [HANDOFF.md, MED_TRACKER.md, CATALOG_ARCHITECTURE.md, SESSION_2026-11-16.md, WORK.md]
---

# Checkpoint — open this first when working inside `engines/triptych-engine/`

**Orientation:** this engine is a path-gem inside the VAMP host app
(`VAMP/Gemfile` → `gem "triptych", path: "engines/triptych-engine"`,
mounted at `/trip`). Most services run under plain `ruby` (no ActiveSupport);
the Rails-dependent parts (`MedSync`, models, jobs, controllers) run from the
VAMP root: `bin/rails <task>` / `bin/rails runner`.

**Doc map:**
- `CATALOG_ARCHITECTURE.md` — mermaid diagrams: sourcing, update paths,
  two-DB object model, two-generation gotchas. **Read this if confused.**
- `HANDOFF.md` — phase state + next steps (steps 1–4 now DONE).
- `MED_TRACKER.md` — MED absorption plan P0–P5 + decisions D-MED-1..7.
- `SESSION_2026-11-16.md` — this session's full work log in VAMP.
- `WORK.md` — original architecture spec (D1/D3/D5/D6/D7 open decisions).

## State as of 2026-11-16

- **Engine is self-contained.** `vendor/MED` is no longer a runtime
  dependency: `beat_analyzer/` (python sidecar, code only) and
  `media/med_catalog_reference.db` (frozen 2,576-row legacy catalog) were
  extracted into the engine. The 11 GB vendor media tree + venv are cleared
  for cold storage.
- **Catalog live:** `media/catalog.db` — 118 entries from `data/CATALOG/`
  (17 releases, 11 alts, 90 stems). Rebuild: `ruby scripts/ingest_catalog.rb --reset`.
- **Analysis done:** 51/51 eligible rows `bpm_source='librosa'`
  (28/28 songs + 25/25 Vocal·Backing·Drums stems); `time_signature` +
  `transient_map_path` populated.
- **MedSync ran in VAMP:** +28 takes, +90 stems, +14 works; 9 multitrack
  takes. Coexists with 1,579 legacy-generation takes (inert — resolver only
  reads the catalog).
- **Resolver verified:** 28 tracksets (26× 4/4, 2× 6/8, 9 vocal-stemmed).
- **Dashboard verified:** `/trip/suno` + playlists + JSON API all 200.
- **Python:** system `python3` with global librosa — **no venv needed**
  (`beat_analyzer/venv/` left in vendor, dead).

## Key config (`lib/triptych/config.rb`, all env-overridable)

| Accessor | Default | Env override |
|---|---|---|
| `med_db_path` | `media/catalog.db` | `TRIPTYCH_MED_DB_PATH` |
| `legacy_med_db_path` | `media/med_catalog_reference.db` | `TRIPTYCH_LEGACY_MED_DB_PATH` |
| `python_scripts_dir` | `beat_analyzer/` | `TRIPTYCH_PYTHON_SCRIPTS_DIR` |
| `catalog_source_dir` | `data/CATALOG/` | `TRIPTYCH_CATALOG_SOURCE_DIR` |
| `suno_export_path` | `data/suno-explorer-full-backup-2026-11-06.json` | `TRIPTYCH_SUNO_EXPORT` |
| `media_root` / `analysis_output_dir` | `media/` / `media/analysis` | `TRIPTYCH_MEDIA_ROOT` / `TRIPTYCH_ANALYSIS_OUTPUT_DIR` |
| pull dest (ops script only) | `media/cold_pull` | `TRIPTYCH_PULL_DEST_ROOT` |

## Next work (engine-side, in order)

1. **Section detection** — `bin/rails triptych:detect_sections` (runs
   `SectionDetectJob` → `beat_analyzer/detect_sections.py` →
   `triptych_sections`). 1,538 takes are `segment_status='pending'`
   (incl. all 28 new takes — the interesting ones).
2. **Port remaining P2 drivers** — `beat_analyzer/backfill_time_sig.rb`,
   `dedup.rb`, `generate_tracksheets.rb` → engine scripts/jobs (pattern:
   `scripts/analyze_catalog.rb`).
3. **Backfill heuristic** — pick ~10% of `med_catalog_reference.db` worth
   keeping; input = `/trip/suno` data (liked + unlocked + genre gaps).
   Then ingest those files into `data/CATALOG/` + re-ingest.
4. **Legacy-take cleanup decision** — 1,579 takes with dead
   `HQ/STUDIO/MED` master_paths: prune, keep for re-linking, or wait for
   cold-storage return (paths self-heal if MED lands back at that path).
5. **P4/P5** — VAMP media layer outline; MED retirement (effectively done
   once vendor copy leaves the disk).

## Gotchas

- **`suno_id` is not unique across `triptych_takes`** (one per catalog
  generation). `MedSync#find_parent_take` resolves through the live catalog
  first — keep that ordering if you touch it.
- **`TracksetResolver` reads `media/catalog.db` directly**, not the AR
  tables. A take is resolvable iff its catalog entry has
  `bpm_source='librosa'` AND `available=1`.
- **`bin/rails triptych:sync` prints its summary twice** — rake file loads
  twice; cosmetic, harmless.
- **`.windsurf/scripts/`** has stale copies of `pull_media_from_cold.rb` /
  `relink_master_paths.rb` (gitignored, can't be tool-edited — delete or
  ignore).
- **`config/initializers/triptych.rb` was deleted** (VAMP) — it hardcoded
  the dead `HQ/STUDIO/MED` path. Engine defaults are the single source now;
  don't recreate it unless VAMP genuinely needs an override.
- **`contrition` stems are mp3** — re-export to wav when convenient.
