---
type: checkpoint
name: triptych-listener-feedback-checkpoint
description: Consolidated checkpoint for the listener-feedback/radio-break build — supersedes HANDOFF.md, TOUCH_UPS.md, LISTENER_FEEDBACK_SESSION_2026-12-04.md (archived in docs/dev/dec)
date: 2026-12-05
version: triptych-0.1.0
status: active
---

# Triptych listener-feedback checkpoint — 2026-12-05

Single continuity doc for the radio/listener-feedback build. Read this first;
then `docs/LISTENER_FEEDBACK_TRACKER.md` (LFB-### items) and
`docs/LISTENER_FEEDBACK_SPEC.md` (v0.4). Archived predecessors live in
`docs/dev/dec/` — trust this doc over them where they disagree.

## Where the build stands

**Done and verified:**
- **v2 feedback capture + v3 listening model** — obj-STI Rating/Listen records,
  favorites lane sync, listener-scoped queries, player UI keys (disabled during
  breaks). 32 host integration tests were green pre-B1.5.
- **B1 hand-made breaks** — `Triptych::Radio::Break` (obj STI), `SongKey`
  (validated: all 12 real songs resolve to `data/lyrics/<key>.md`), `Schedule`
  interleaving (breaks air on the song's own frequency; "after" follows the
  song), player playback (unvoiced breaks skip on air), full library UI at
  `/trip/radio/breaks`.
- **B2 scripted breaks** — `ChannelArc`, `Writers` seam, `radio_breaks.yml`
  control pack, `BreakWriter` with provenance/lyrics/repeat-avoidance, generate
  endpoint + UI. Generation verified end-to-end in dev.
- **B1.5 writers_room boot repair (LFB-350/351/352)** — the big unlock:
  writers_room had never worked in the host (missing DB, gem constant
  collision, Rails-8/postgres incompatibilities). Now: vendored llm_kit is
  `WritersRoom::LLMKit`; accounts dropped (no Account model exists — columns
  are inert nullable soft refs); vendor-synced fixes for enum syntax and the
  postgres-only `@>` query. **Verified live: persona seam creates
  project+character+profile+card end-to-end; tarot engine + dealer load.**
- **LFB-353** — persona cards carry `tts_model` (dev-free heygen tier) +
  `voice_id` slot for B3.
- **LFB-355** — 13 voice-ready breaks seeded in dev (7 sponsor commercials,
  3 Yogi Watson talk-shorts, 3 Local Focus lead-ins) — drafts, unvoiced.
- **LFB-354** — host test-db hygiene repaired in VAMP: duplicate blish
  migration removed from `db/migrate_triptych` (canonical migration remains),
  test metadata repaired, test primary schema-loaded with all 52 migration
  versions stamped. `radio_break_generation_test.rb` and the full host
  triptych integration suite are green (45 runs, 229 assertions). Two small
  latent issues fixed along the way: persona creation now queries
  `WritersRoom::CharacterProfile` directly because `after_create` leaves the
  `character.profile` association cached nil, and the arranger waveform test
  no longer depends on whether catalog audio happens to exist locally.

**Operator parallel work (committed):** Web Audio tuning transitions with
static sweeps + distance-aware timing (TOUCH_UPS.md, archived); arranger
preview/selection UX touch-ups.

## Anti-drift architecture (spec v0.3/v0.4 — do not violate)

- New break code in `Triptych::Radio` only; writers_room reached ONLY through
  `Triptych::Radio::Writers` (persona lookup, talk-shorts).
- Use `Triptych::LLM`/`Triptych::Prompts`, never writers_room's parallel
  machinery, for new generation.
- No new tables — objs/STI. Generated content never airs until approved.

## Operator decisions

- **OD-1** song_key: strip variant suffixes (`Suckerpunch-2` → `suckerpunch`),
  apostrophes fold before parameterizing.
- **OD-2 (amended)** dev-first free/low-cost: LLM default
  `nvidia/nemotron-3-ultra-550b-a55b:free`; TTS dev tier OpenRouter free
  (heygen/fish-audio); production voices Replicate/directed per
  `docs/content/MODEL_GUIDANCE.md`.
- **OD-3** one DJ persona per channel. **OD-4** dead drama routes deleted.
- Schema: no new migrations without VAMP-context sign-off; prefer general
  schema (objs/conxs/locs/msgs). Inventory: `docs/SCHEMA_INVENTORY_2026-12-05.md`.

## Next steps (in order)

1. **B3 voicing** — TTS rendering service for approved breaks; needs real
   OpenRouter key + ears, so VAMP context. OpenRouter audio: `POST /api/v1/audio/speech`,
   savvy_openrouter 0.4.1 already has `Resources::Audio#speech`. Exact voice
   IDs/formats unresolved — first task of B3.
2. **B4 talk-shorts** — writers_room scene pipeline per channel arc.
3. **v4 repoint** — TracksetResolver onto the listening model.
4. LFB-010..013 catalog re-analysis — operator says a previous session covered
   it; confirm before scheduling.

## Content canon (docs/content/)

`STATION_BIBLE.md` (3 stations: KMTM Meantime/western purgatory, WVDO
Voodoo/NO torch-jazz, KROT Carrot/Shasta underground; shows, sponsors, myth
mapping; pinned: The Quiet Between Us serious podcast + hidden LEFT HAND PATH
station). `VOICE_READY_SCRIPTS.md`, `GENERATOR_PROMPTS.md` (PromptBuilder-
compatible `{{slot}}` vars), `MODEL_GUIDANCE.md` (live-verified models).

## Hard-won gotchas

- Obj ids are UUID strings — never `.to_i` them.
- Engine unit tests: `bundle exec ruby -Itest -Ilib test/triptych/...` with
  plain Minitest + `SchemaBridge.boot_in_memory_sqlite!`.
- Host verification: `bin/rails runner` from the VAMP root, never engine root
  (`bin/dev` is host-only). Boots take 2-4 min — batch diagnostics into script
  files under `VAMP/scripts/` (see `verify_lfb352.rb`) rather than iterating
  one-liners.
- Phlex: no inline event handlers; pass `form_authenticity_token` into views.
- `vendor/wr` is the canonical writers_room reference and is AHEAD of the
  vendored copy on host-compat fixes — sync from it when rot surfaces.
- writers_room models are fragile legacy: validate chains end-to-end in dev
  before assuming any seam works.
- Never duplicate a migration version across `db/migrate` and
  `db/migrate_triptych`; both paths are appended now, and schema loads hard-fail
  on duplicates even when normal dev migration does not.
- Rails 8 association readers do not accept `profile(true)`; use a direct
  finder when an `after_create` callback may have poisoned the association cache.
- `engines/musicwall` missing in host — symlinked from reference copy (P-2).
