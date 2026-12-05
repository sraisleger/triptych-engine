---
type: handoff
name: triptych-listener-system-handoff
description: Session handoff — parallel playlists, tombstone radio, listener-feedback spec, catalog re-analysis in flight, inventory corrections
date: 2026-12-03
status: active
---

# HANDOFF — Triptych listener system (2026-12-03)

## Read these first

1. `docs/LISTENER_FEEDBACK_SPEC.md` (v0.3 active) + `docs/LISTENER_FEEDBACK_TRACKER.md` (LFB-### items) — the phased plan: radio → tarot
   player → hexagram → astrology → dashboard. v0.1 draft preserved alongside with
   operator inline annotations (>> markers) — those annotations are requirements.
2. `profilers/audio_profiler/punchlist.md` (in VAMP root) + `docs/AUDIO_PROFILER_TRACKER.md`
   — the profiler's state and deferred items.
3. This file.

## In flight RIGHT NOW

**Catalog re-analysis of the NEW catalog** (`VAMP/public/audio/catalog`, 16 folders)
launched as background process: `ruby tmp/batch_logs/reanalyze_new_catalog.rb`,
log at `tmp/batch_logs/reanalyze_new.log`. FORCE full pipeline, ~$2 cost, est. 45-90 min.
New file_paths mean NEW audio_profiles rows — the old public/catalog rows still exist;
dedup/cleanup is a decision for the operator (do NOT bulk-delete without confirmation).
Check completion with `grep -c "OK " tmp/batch_logs/reanalyze_new.log`
**Complete** 


## What's shipped and working (all committed)

- **AudioProfiler** — full pipeline, 60 profiles, all features: semantic v3 (gender/
  register), delivery analysis, sections/groove UI, radar + catalog map, media player,
  Ragnar auto-indexing. Suite green (104+ runs).
- **Parallel playlist arranger** (`/trip/playlists`) — objs-STI lanes/items, drag-drop,
  exclusivity mode (default on, `exclusive` param), TagColors style-cluster hues,
  gender stripes. 20 integration/unit tests green.
- **Tombstone radio** (`/trip/radio`) — multiplex prototype port. bands=lanes,
  stations=items, verified against 5 real lanes/49 stations.

## Critical gotchas (learned the hard way this session)

- **Engine routes are INLINE in `lib/triptych/engine.rb`** — `config/triptych_routes.rb`
  is a dead vestigial file. Server restart required for route changes.
- **Nested-repo layout defeats grep/rg** — `lib/writers_room`, `lib/blish`, `lib/backbeat`,
  `lib/subtext` are siblings of `lib/triptych/`, NOT inside it. Always `ls` before concluding
  absence. (This session wrongly declared them absent once — spec corrected.)
- **writers_room/blish/backbeat/subtext deep-read DONE (2026-12-03)** — roles, verdicts and anti-drift boundary rules are in spec v0.3 §Namespace reintegration.
  `engines/prj/wr` = August standalone snapshot for reference (its docs/skills/PUNCHLIST);
  triptych's vendored copy is NEWER — treat triptych as canonical.
- writers_room JS controllers now copied into host `app/javascript/writers_room/controllers/`
  — importmap warnings resolved; they're inert until surfaces use them.
- **ImageBind embedding**: upload endpoint fixed (multipart /v1/files) but live verification
  hit cold-start timeouts; `embedding_timeout` raised to 600s. Verify once before batch use.
- Test env sessions use null_store — flash/session-dependent tests need the workaround
  documented in the tracker.

## Immediate next moves (operator's priority order)

1. When batch finishes: re-run the script once for stragglers (idempotent), then spot-check
   gender/prompt-match accuracy on a few tracks.
2. Lyrics loader fix (stage-direction stripping + prompt-match audit) → final catalog run.
3. v2 feedback capture per spec: timecoded ratings, affect emoji (1x8 vocabulary in spec),
   weak implicit signals. Bakelite buttons + endpoints.
4. Tarot player = refurbishment of existing Divination machinery (TracksetResolver re-pointed
   at multiplex catalog + audio_profiles — THE core adaptation).
5. Dial transition effect: port multiplex's canonical implementation more faithfully.

## Multiplex reference

`engines/prj/multiplex` stays as reference — dial transitions, RadioDashboardPlayer,
feedbackService.ts semantics (down/up/fav, beloved-locks-rendition) are the v2 blueprint.


## UPDATE 2026-12-03 late: suno-matched lyrics + corrected re-run

- `scripts/extract_suno_lyrics.py` (VAMP root) regenerates `data/lyrics/*.md` from
  suno-explorer-full-backup-2026-12-01.json. **Duration fingerprinting (±2s) against all
  377 liked clips matched 66/67 catalog files** — far more reliable than title matching
  (clip titles are working titles/mashup chains). Lyrics are bracket-cleaned: section
  markers kept, performance directions stripped (the gender-contamination fix).
  Per-variant style prompts are attributed to catalog file suffixes.
- Review before trusting blindly: some duration matches may be collisions or reveal
  mislabeled files (e.g. Suckerpunch-2 matched a "LADER demo" clip — investigate).
  `git diff engines/triptych-engine/data/lyrics/` shows exactly what changed.
- First re-run only profiled 5 files: rake batch LIMIT defaults to 5. Corrected run
  in flight: tmp/batch_logs/reanalyze_new2.log with LIMIT=100. Monitor:
  grep -c "\[complete\]" tmp/batch_logs/reanalyze_new2.log
- The 5 preview tracks (Dusty_Horizon_Serenade etc.) don't exist as liked clips —
  they're truncated previews; expect no lyrics match for those.
