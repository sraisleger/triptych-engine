---
type: readme
name: triptych-summary
description: Current state of the Triptych engine — what works, what was just done, what's next (plain-language living summary)
date: 2026-11-02
status: current
supersedes: docs/STATUS_2026-11-01.md (deep audit, still accurate for history/priorities)
tags: [triptych, status, summary]
---

# Triptych — Where We're At (2026-11-02)

This is the quick-read living summary. For the full audit with evidence and command history, see `docs/STATUS_2026-11-01.md`. Last code state: everything below reflects the tree as of today, including uncommitted changes listed at the bottom.

## What works right now (verified by me, by hand)

Boot the app (`bin/rails server` from the VAMP root) and open `http://localhost:3006/trip`. Everything below was exercised end-to-end on 2026-11-01/02, not assumed:

- **Front door (`/trip`)** — the daily tarot draw ritual, now with a nav bar (added 2026-11-01).
- **Catalog (`/trip/catalog`)** — every work in the collection (~1579 takes) with ready counts, cover-cohort gaps, stems, and locality. Filters and per-work drill-downs.
- **Albums (`/trip/albums`)** — the shelf, the player, and the album maker. The full flow was verified by hand: start album → 127-segment playlist across 3 tracks → switch variant A→C mid-track (server accepted, new manifest correct) → edit form → make a new album. Audio bytes serve (init.mp4 + segment fetches return real data). The only untested-by-a-human bit is hearing the crossfade during a variant switch — that needs ears, one listen.
- **Stage (`/trip/sessions/:id/stage`)** — the listening-session player. Renders for all existing sessions; playlist manifests serve.
- **Takes browser (`/trip/ops/takes`)** — raw per-work take listings.
- **Song readings (`/trip/readings`)** — the 15 curated per-song tarot readings from `prj/song_readings.md`, rendered as liner notes: card art, reversals, hexagram stance, prose. 5 of 15 link to catalog works; the rest auto-link once their works are imported. (Needs one server restart to pick up the new route.)
- 41 of 1,579 takes are segmented and ready; 1,973 of 2,576 catalog files are on local disk.
- 26/26 unit tests green.

**The one thing I fixed to make any of that findable:** the app's front door linked to nothing. Added the nav bar (Catalog / Albums / Takes) to both the spread page and the Stage page on 2026-11-01. That's why it felt like there was "nowhere to see the tracks" — the pages existed but were undiscoverable.

## What was done in the last two sessions

1. Verified the whole album feature end-to-end (the "browser verification" that was pending in the build tracker — done via curl against the running server).
2. Added the nav bars (spread page + stage page).
3. Renamed all 156 tarot card images (`scripts/rename_tarot_images.rb`): 22 upright + 22 reversed majors (Fool→World), 14 + 14 per suit (Ace→King), e.g. `MAJOR/the_fool.webp`, `CUPS/ace_of_cups-rev.webp`. Pairing validated against the `-0`/`-1` generation markers before applying; script is idempotent and safe to re-run.
4. Wired `app/assets/images` into the engine's asset paths (`lib/triptych/engine.rb`) so the card art serves through Rails. Verified a card resolves in the asset load path from a real boot.
5. Measured the app's memory footprint (see below).
6. Built the song readings feature (2026-11-02 evening): migration + model + parser (`app/services/triptych/song_readings/parser.rb`, pure Ruby, 6 unit tests) + import script (`scripts/import_song_readings.rb`, idempotent by position) + route + controller + Night-Cyclorama view + Readings nav link on all four surfaces. Import: 15 readings, 5 works linked, 0 missing card images; render-verified 74 card images all resolving to digest asset URLs. Suite: 26 + 6 runs, 0 failures.

## The memory situation (your 4 GB question)

Measured with `/usr/bin/time -v` on 2026-11-02: **a bare Rails boot of VAMP peaks at ~4.2 GB and settles around 3 GB.** So yes, your observation is right, and it is normal *for this app* — not a sign something's broken. Why it's big: VAMP mounts many engines at once (Triptych, Studio, Musicwall, Blackbox, ListenerProfiler…), the WritersRoom codebase also lives in this engine, the app holds 6 SQLite database connections, and the gem tree is large. Long-running dev servers also drift upward over days/weeks. Practical advice: run one Rails process at a time, restart the server when it feels bloated, and expect ~3-4 GB per process as the floor. Don't try to fix this; it's the app's shape.

## Song readings (`prj/song_readings.md`) — BUILT 2026-11-02

Live at `/trip/readings` after a server restart. Data model: `triptych_song_readings` (position, title, work link, hexagram number/name, cards JSON, prose). The markdown stays the source of truth; re-run `bin/rails runner engines/triptych-engine/scripts/import_song_readings.rb` to refresh. Card names map mechanically onto the renamed image files. Works: 5 of 15 linked (whiskey-sour, the-vacuum-of-your-love, are-we-larping, next-moves-on-you, and — via apostrophe-stripping — Next Move's On You); the other 10 songs aren't in the catalog yet and show as "unlinked" until they are.

Still open for later: tie the readings surface to the album player (reading follows the playing track), and the suit/court/major/hexagram → audio-selection mapping hinted at in the markdown's last line.

## WritersRoom re-integration — closer than you think

The WR code never left: ~150 files still live in this engine (`app/models/writers_room/`, `app/controllers/writers_room/`, channels, jobs, and the tarot engine at `lib/writers_room/engines/tarot/spread_engine.rb` that Triptych's Dealer already uses daily). Its routes file (`config/routes.rb`) is intact, and its DB migrations exist. What's dark is the mount: the host app only mounts `Triptych::Engine` at `/trip` — there is no `mount WritersRoom::Engine`. Re-integration is therefore mostly **re-mounting + smoke-testing** (and reviving whatever nav links you want), not porting code. A modest task, not a rebuild.

## Tracks: where they come from, and where they're going

How it works today: the MED app is really just an index. `bin/rails triptych:sync` reads MED's `catalog.db` and upserts `triptych_works` / `triptych_takes` / `triptych_stems`; each take's `master_path` points at a real audio file on local disk (the `HQ/STUDIO/MED` tree). Playback streams segments straight off those files. So dropping MED the *app* would not strand anything — Triptych only needs file paths plus its own tables.

Adding new tracks today means: land the files in the MED tree, reconcile them into `catalog.db` (MED-3), run `triptych:sync`, then segment the ready takes.

Recommended direction (when you're ready): keep the files local and Triptych-owned. A `media/` folder inside the engine (git-ignored) plus a scanner/import rake task that upserts takes directly from filenames + folder conventions — bypassing MED entirely for new material — and reuses the existing v2 segmenter. The existing 1,579 takes keep working unchanged (their paths already point at local disk). Estimated effort: roughly a day including segmentation hookup. Engine-as-git-assets is not recommended for audio at GB scale.

Also noted: the Stage has no skip-to-next-track control by design (ritual: phases auto-advance; the Deal panel offers candidates; Splice swaps the current take). Free track selection lives on the album player. A skip button on Stage is a small add if you want it.

## What's left, in order

1. **Commit** the song-readings build (~10 files on top of your `977bba1`).
2. **WR re-mount** — mount the engine, smoke the dashboard, wire a nav link.
3. **Test harness fix** — `bin/rails test` for this engine is broken (minitest optparse + no DB in the standalone harness); the feature suite (`v1_feature_test.rb`) can't run. Fixing this protects everything after it.
4. **Punchlist reconciliation** — 63 done / 21 open / 13 blocked; at least P2-3, P1-6, MED-2b were fixed in code without being checked off.
5. **Tracks decision + import** — per the recommendation above, when you've picked the folder.
6. Bigger engine features when you want them: full-track transitions (P2-12), splice-playlist port of the album pattern (P1-3), MED-side work on demand.
7. One human task for you: listen to an album and switch variants mid-track (keys 1/2/3) — the server side is verified, the crossfade just needs ears.

## Uncommitted right now (as of this writing)

13 paths on top of your `977bba1` commit — the song-readings build: new `readings.rb` view, `readings_controller.rb`, `song_reading.rb` model, `song_readings/` parser service, migration `20261102000001`, `import_song_readings.rb`, `song_readings_parser_test.rb`; modified `SUMMARY.md`, the four nav surfaces, and `lib/triptych/engine.rb` (route). Everything before this was committed in `977bba1`.

---
*Maintained by Cascade. Update this file whenever the state of the project changes materially.*
