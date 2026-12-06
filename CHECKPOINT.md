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
- **LFB-353** — persona cards carry `tts_model` + `voice_id` slots; B3 set the
  dev default to live-verified `fish-audio/s3-pro:free` (MP3, provider-default voice).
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
- **LFB-405 Timewave Audio first pass** — `/trip/almanac` now provides the
  astrology/timewave player: server-rendered timewave plot, date tuning,
  cosmological reading/musical axes, deterministic playlist preview, lane
  materialization with provenance, and generated-card display. It uses a direct
  heuristic mapper for now; the Virgo playlist card is fixed placeholder artwork
  pending richer sign/card mapping.
- **LFB-400/404 resolver + Hexagram Audio first pass** —
  `Triptych::Divination::AudioProfileResolver` is the multiplex/full-track
  sibling resolver (the MED/stem `TracksetResolver` is unchanged), and
  `/trip/hexagram` now casts or tunes six lines, derives primary/transformed
  hexagrams and spread templates through existing WritersRoom I Ching/tarot
  APIs, deals a playlist through AxisMapper/Dealer into audio profiles, and
  materializes it as a normal radio lane with cast/spread/item provenance.
  Small catalogs can return a clearly marked relaxed-fit selection when the
  cast constraints are unsatisfiable. Focused hexagram suite: 11 runs,
  104 assertions, 0 failures; full host triptych suite after the change:
  60 runs, 356 assertions, 0 failures.
- **B3 voicing (LFB-600..603)** — `Triptych::Adapters::Voice` wraps OpenRouter
  `/audio/speech`; `Triptych::Radio::Voicer` resolves persona voice metadata
  through the `Writers` seam, writes MP3s under `public/audio/breaks/`, probes
  duration, and stamps voice provenance. Approved breaks now expose
  voice/re-voice actions; editing a voiced script invalidates stale audio so
  mismatched takes do not air. Live smokes verified through the real service:
  Fish free returned a 29,675-byte MP3 (1.85s); HeyGen free returned PCM with
  `bram` and ffmpeg normalization produced a 16,100-byte MP3 (1.65s). Full host
  triptych integration suite: 49 runs, 252 assertions, 0 failures.
- **Break-library operations hardening** — `/trip/radio/breaks` is now a
  full-width operations surface: status summary, generated-content index grouped
  by draft/approved/retired, attachment metadata (channel/song/placement/audio),
  a right-side operator-flow rail, larger readable form controls, and explicit
  approved-but-unvoiced warnings. Schedule behavior now excludes unvoiced
  approved breaks instead of inserting silent dead-air slots, and BreakWriter
  refuses to persist empty model output.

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

1. **B4 talk-shorts** — writers_room scene pipeline per channel arc. B3 is
   implemented and live-smoke-verified; remaining voicing work is ears-on
   persona auditions/voice-id assignment and production-provider selection.
2. **v4 completion** — the audio-profile resolver now exists as the multiplex
   sibling and powers Hexagram Audio, but `Recommend::Dealer` still serves the
   seam/take live-remix world; tarot-player UI and ratings-aware generation
   remain open.
3. LFB-010..013 catalog re-analysis — operator says a previous session covered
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
  Inside Phlex/Rails components, bare `format` resolves to the wrong helper —
  use `Kernel.format` for numeric formatting.
- `vendor/wr` is the canonical writers_room reference and is AHEAD of the
  vendored copy on host-compat fixes — sync from it when rot surfaces.
- writers_room models are fragile legacy: validate chains end-to-end in dev
  before assuming any seam works.
- Never duplicate a migration version across `db/migrate` and
  `db/migrate_triptych`; both paths are appended now, and schema loads hard-fail
  on duplicates even when normal dev migration does not.
- Rails 8 association readers do not accept `profile(true)`; use a direct
  finder when an `after_create` callback may have poisoned the association cache,
  and reload the character before returning a newly-created persona.
- OpenRouter speech facts (live-verified): Fish free variants return MP3 with
  no required voice; HeyGen free returns 44.1kHz mono PCM and needs a published
  voice such as `bram`/`gareth`. Free variants are visible in the general
  Models API but absent from the speech-model detail endpoint.
- `engines/musicwall` missing in host — symlinked from reference copy (P-2).
