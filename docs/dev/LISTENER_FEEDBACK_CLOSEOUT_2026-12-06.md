---
type: report
name: listener-feedback-closeout-review
description: Closeout summary and review of the Listener Feedback & Playlist Generation build spec v0.4 — completion assessment per section, deviations, verification evidence, and items transferred to the punchlist
date: 2026-12-06
version: triptych 0.1.0
spec: LISTENER_FEEDBACK_SPEC.md v0.4
tracker: LISTENER_FEEDBACK_TRACKER.md
status: final
---

# Listener Feedback & Playlist Generation — Closeout Review

**Date:** 2026-12-06 · **Spec:** v0.4 (2026-12-03) · **Tracker:** all build items closed except where noted

## Contents

1. [Verdict](#verdict)
2. [What the spec set out to build](#what-the-spec-set-out-to-build)
3. [Completion by section](#completion-by-section)
4. [Verification evidence](#verification-evidence)
5. [Deviations from the spec text](#deviations-from-the-spec-text)
6. [Items transferred to the punchlist](#items-transferred-to-the-punchlist)
7. [Newly discovered items (added to punchlist)](#newly-discovered-items-added-to-punchlist)
8. [Decisions register](#decisions-register)

## Verdict

**The spec is complete.** Every build item in the dependency order — baseline,
B0, v2, v3, B1, B1.5, v4, B2, B3, B4 — is implemented, tested, and where
applicable live-verified in dev. The only open tracker items are the P0 catalog
re-analysis confirmations (operator-owned verification, explicitly non-blocking
since the spec was written) and the three B5 *optional* integrations, which the
spec itself framed as optional. Both groups now live on the punchlist.

The build survived contact with reality in the ways that matter: the
writers_room host rot (B1.5) was discovered, diagnosed, and repaired inside the
spec's boundary rules; the divination players shipped with sibling resolvers
rather than invasive rewires; and the final round of operator feedback —
playlist hygiene and embedded players — landed as a polish pass on 2026-12-06
without architectural churn.

## What the spec set out to build

A system of listening experiences over the operator's own catalog, all feeding
one feedback stream: the tombstone wireless, tarot/hexagram/timewave
divination players that generate constrained playlists, feedback capture
(explicit keys + implicit signals), a listening model (favorites, listens),
and the radio-break pipeline reintegrating writers_room/blish/backbeat/subtext —
hand-made breaks, scripted generation, voicing, and scene-driven talk-shorts —
under strict anti-drift boundary rules (radio code only reaches writers_room
through the `Triptych::Radio::Writers` seam; no new tables; generated content
never airs unapproved).

## Completion by section

| section | items | status | notes |
|---|---|---|---|
| Baseline | LFB-000/001 | ✅ | namespace tests green; v1 baseline recorded |
| P0 data quality | LFB-010..013 | ⬜ punchlist | operator verification owned; non-blocking by spec design |
| B0 namespace cleanup | LFB-020..023 | ✅ | publishing client fixed, dead drama routes deleted |
| v2 feedback capture | LFB-100..107 | ✅ | Rating obj-STI, keys UI, implicit signals, cross-lane pooling decision |
| v3 listening model | LFB-200..202 | ✅ | Listen records, auto favorites lane, listener seam |
| B1 hand-made breaks | LFB-300..305 | ✅ | SongKey validated over the real catalog, Schedule interleaving, library UI |
| B1.5 writers_room repair | LFB-350..355 | ✅ | the big unlock — WR had never worked in the host |
| v4 divination players | LFB-400..406 | ✅ | all six players/resolver/dealer items closed 2026-12-06 |
| B2 scripted breaks | LFB-500..506 | ✅ | BreakWriter, control pack, provenance, model badge |
| B3 voicing | LFB-600..603 | ✅ | OpenRouter free tiers live-verified (Fish MP3, HeyGen PCM→MP3) |
| B4 talk-shorts | LFB-700..705 | ✅ | scene pipeline, premise resolution, multi-voice stitching, lore storage |
| B5 optional integrations | LFB-800..802 | ⬜ punchlist | optional by spec; unstarted |

## Verification evidence

- **Host integration suite** (2026-12-06, combined tarot/almanac/hexagram/
  arranger/feedback/render selection): **55 runs, 325 assertions, 0 failures**.
- **Talk-short focused suites** (2026-12-05): host 5/36, regression selection
  23/121, engine radio_breaks 19/36, break_writer 7/25 — all green.
- **Live dev verification, divination players** (2026-12-06): practice spread
  drawn on the E&A deck (gondolier/Death anchor), 14-track lane across four
  phase cards, song card locked at seq 1, ratings overlay honored, deal
  appended with role provenance, lane preselected in the wireless. Repeated
  for almanac and hexagram.
- **Live dev verification, talk-shorts** (2026-12-05, operator-confirmed):
  multiple generated examples reviewed ears-on by the operator; confirmed
  loading correctly into playlists.
- **Live verification, embedded wireless** (2026-12-06): payload carries the
  generated lane plus favorites only; band labels per surface (the reading /
  the timewave / the cast); autoselect arms without autoplaying; dial paints
  the first playable station; breaks interleave per the schedule.

## Deviations from the spec text

Recorded here so the spec can be honestly closed rather than silently amended:

1. **Sibling pattern instead of rewires (v4).** LFB-400/401 were written as
   re-pointing/rewiring the stem-world resolver and dealer. Both were closed
   with full-track *siblings* (`AudioProfileResolver`, `TrackDealer`) that
   leave the seam/take live-remix machinery untouched. This is strictly
   better than the spec text and is now decision D-9.
2. **Talk-short scene transport is not stock RubyLLM (D-7).** Scene execution
   routes through `Triptych::LLM`/SavvyOpenrouter because the host replaced
   RubyLLM configuration; the SceneDirector subclass exists only for
   orchestration compatibility.
3. **Quiet Between Us lore storage (D-8).** The spec deferred the decision
   between obj data and lyric front-matter; front-matter won — handwritten
   `quiet-between-us` YAML in the existing per-song lyric files, no new table.
4. **Generated-content radio is embedded, not tombstone-only (2026-12-06).**
   The spec assumed `/trip/radio` as the playback surface for generated lanes.
   Operator feedback: the tombstone is a mobile/simple surface that doesn't
   carry the Night Cyclorama world. Each divination player now embeds the
   `EmbeddedWireless` receiver — the same radio-player brain with a cyclorama
   skin, restricted to the fresh lane plus favorites. The radio endpoint
   remains as the mobile surface.
5. **Playlist hygiene rules are product law (2026-12-06).** One rendition per
   song per generated playlist, 6–16 tracks target band, enforced at the
   resolver, the cross-phase allocator, the timewave trackset, the favorites
   lane (most-recently-favored rendition wins), and the deal pool.
6. **OD-2 amendment direction.** The spec's v0.4 amendment *proposed* favored
   Replicate-first voicing; the operator's confirmation amended it the other
   way in practice — OpenRouter free tiers through the whole dev phase,
   Replicate as the production upgrade path. The tracker register is correct;
   the spec's "awaiting operator confirmation" is now stale.

## Items transferred to the punchlist

Already present, still open, still operator-owned:

- **LFB-010..013** — catalog re-analysis verification: confirm the LIMIT=100
  re-run completed, review duration-fingerprint lyric matches for collisions,
  spot-check gender/prompt-match accuracy, decide on dedup of old catalog rows.
  The spec itself warns the catalog must be re-analyzed before v4 generation
  *counts* — the players work, but selection quality is bounded by catalog
  data quality (see also the preview-track note below).

Transferred with this closeout:

- **LFB-800** Blish file-drop publish of approved scripts (BlishPublishable).
- **LFB-801** Backbeat::ItemBridge sibling + EnergyDimension DJ tone hints.
- **LFB-802** optional Backbeat Listener hydration from Rating objs.
  (B5 was specified as optional integrations; none block anything.)

## Newly discovered items (added to punchlist)

1. **Timewave playlist artwork is a fixed placeholder** — `cards/TW/virgo.jpeg`
   regardless of sign/card. Real sign/hexagram/card mapping is open visual work.
2. **Quiet Between Us content layer unwritten** — the front-matter machinery
   exists and is preferred by premise resolution, but no per-song lore has been
   hand-written yet. The full verbatim generator/casting expansion also remains.
3. **Persona voice assignment** — audition tooling exists
   (`scripts/audition_radio_voices.rb`); running it and assigning voice ids to
   persona cards is ears-on operator work.
4. **`preview-1` and other non-song catalog entries enter selections** —
   preview/fragment rows in the profiler catalog are valid acoustic candidates
   and get picked into generated playlists. Belongs to the P0 catalog-quality
   thread; possibly a filterable flag rather than a deletion.
5. **Tombstone wireless visual world** — `/trip/radio` is deliberately the
   simple mobile surface, but it no longer matches the Night Cyclorama world
   the rest of the product lives in. Open question: restyle, replace, or leave
   as the road-kit receiver. Not urgent — embedded players now cover desktop.
6. **Dev-server hygiene** — long-running dev servers serve stale engine `lib/`
   code (Zeitwerk reload does not reach everything in this host); wedged pumas
   also hold `tmp/pids/server.pid` and break `bin/dev`. Restart after engine
   lib changes; the IPv6 localhost listener can wedge while IPv4 keeps working.
7. **The Left Hand Path hidden channel** — spec'd in the content layer
   (unlisted lane, dead-dial tuning trigger); explicitly post-B4 and never
   scheduled. Carried as a content-layer sketch, not a commitment.

## Decisions register

Full register lives in the tracker. The load-bearing ones for closeout:

- **D-7** talk-short scene transport: Triptych::LLM/SavvyOpenrouter.
- **D-8** Quiet Between Us lore: lyric front-matter, no new table.
- **D-9** full-track dealer is a sibling, not a rewire (mirrors LFB-400).
- **D-10** album-deck station labels follow the talk-short station fiction
  (KMTM/KROT/WVDO); the older WENA-style lane display names are a separate
  pre-existing convention.
- **OD-1..5** operator decisions as amended — song_key derivation, OpenRouter
  dev TTS with Replicate production path, one DJ persona per channel, dead
  drama routes deleted, cross-lane pooling by audio_profile_id.

---

*Closeout prepared 2026-12-06 against tracker state at commit-time of the v4
completion. Trust the code over this document after one month.*
