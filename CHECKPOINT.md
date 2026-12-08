---
type: checkpoint
name: triptych-listener-feedback-checkpoint
description: Consolidated checkpoint for the listener-feedback/radio-break build — supersedes HANDOFF.md, TOUCH_UPS.md, LISTENER_FEEDBACK_SESSION_2026-12-04.md (archived in docs/dev/dec)
date: 2026-12-06
version: triptych-0.1.0
status: active
---

# Triptych listener-feedback checkpoint — 2026-12-06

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
- **B4 talk-shorts first pass (LFB-700..703)** —
  `Triptych::Radio::Writers.talk_short!` now runs a bounded writers_room scene
  on the station project with DJ + rotating station guest, Subtext active,
  Triptych::LLM/SavvyOpenrouter transport, plain-transcript extraction,
  operator/tarot/song/quiet-lore premise resolution, station-bible
  context, cost/call provenance, and draft-only human gating. `/trip/radio/breaks/generate` queues `TalkShortJob`; voicing
  stitches per-speaker HeyGen segments with Fish fallback into one MP3. Final
  focused host suite: 5 runs, 36 assertions, 0 failures.
- **v4 completion — Tarot Audio + full-track dealer + ratings overlay
  (LFB-401/402/403)** — `/trip/tarot` is the first-pass tarot player:
  four-deck draw surface (standard + Meantime/E&A/BLA album decks with real
  card artwork), daily-vs-practice spread semantics, song-card anchor locking
  at the head of the lane, phase-governed playlist generation through
  `TarotPlaylist`/`AudioProfileResolver`, and a full-track deal row.
  `Triptych::Recommend::TrackDealer` is the full-track sibling of the seam
  dealer (deepen/shift/change/wild over AudioProfiler rows; lane members and
  down-rated songs never dealt). `Triptych::Divination::RatingsOverlay` is the
  shared ratings policy across all three divination players (downs drop, favs
  lock capped at half, similarity fills via `TrackSimilarity`); almanac and
  hexagram surfaces gained the same honor-ratings toggle. Live-verified in
  dev end-to-end: draw → 14-track lane across four phase cards → deal append
  at seq 15 → lane preselected in the wireless. Combined divination/player
  suite: 34 runs, 249 assertions, 0 failures. **All v4 items are now closed.**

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

## B4 session decisions (2026-12-05)

Operator decisions from the B4 context pass:

- **Execution:** talk-short generation should run as a **background job**, not
  a synchronous library request.
- **Cast/premise:** first pass uses the **station DJ plus a rotating
  station-appropriate guest/caller**. Use `Tarot::StaticStorylines` when lane
  provenance carries tarot/hexagram context; otherwise derive premise from
  song mood/theme and midpoint/falling_action arc placement.
- **Voice casting:** development multi-voice output should assign distinct
  verified HeyGen free voices (`bram`/`gareth`/`nadine`/`tabitha`) per speaker,
  with Fish default as fallback.
- **Host context:** B4 implementation should be resumed from the **VAMP app
  root**, not the isolated engine workspace, because scene execution may need
  host-level job infrastructure plus the existing `savvy_openrouter`/`llm_kit`
  and darkroom integration context. CHECKPOINT.md had noted darkroom only as a
  later tie-in; re-evaluate it explicitly before choosing the scene LLM
  transport.
- **Context verified before stopping:** focused engine tests were green
  (`radio_breaks`, `break_writer`, `scene_director`, `transcript_exporter`,
  `subtext_behavior_engine`): 58 runs, 0 failures, 2 expected writer-harness
  skips. Dev currently has zero `writers_room_scenes`; B4 is the first live
  exercise of that pipeline. Stock `SceneDirector` hard-calls RubyLLM, while
  the host has replaced RubyLLM configuration with savvy_openrouter/llm_kit.

## Spec status: CLOSED 2026-12-06

**The listener-feedback build spec is closed.** Closeout review:
`docs/LISTENER_FEEDBACK_CLOSEOUT_2026-12-06.md`. All open follow-ups
(B5 optional integrations, content/visual polish, newly discovered items)
live on `docs/LISTENER_FEEDBACK_PUNCHLIST.md`.

Final-session additions (2026-12-06, operator feedback round):

- **Embedded wireless** — each divination player (tarot/almanac/hexagram) now
  embeds `Triptych::Views::EmbeddedWireless` above its playlist: the host
  radio-player Stimulus brain with a Night Cyclorama skin, restricted to the
  fresh lane + favorites lane (no station selector). Controller gains
  backward-compatible `autoselect` + `lane.short` support and armed-dial
  painting. `/trip/radio` remains the simple/mobile surface.
- **Playlist hygiene rules** — one rendition per song per playlist, 6–16
  track target band. Enforced at: resolver (within-resolution dedupe),
  TarotPlaylist (cross-phase song keys), CosmologicalTrackset (ranked dedupe),
  favorites sync (most-recently-favored rendition wins), TrackDealer pool
  (lane song keys excluded except the current song for deepen).

## Next steps (in order)

1. LFB-010..013 catalog re-analysis — operator says a previous session covered
   it; confirm before scheduling. NOTE: preview/non-song rows currently enter
   generated playlists — part of this thread (punchlist).
2. **Ears-on/content polish** — voice auditions + persona voice ids,
   handwriting Quiet Between Us lyric-frontmatter lore, verbatim generator
   expansion. All punchlisted.
3. **Tarot player concept review** — operator is reviewing whether the tarot
   generator's constraint logic needs to be more legible in the UI (what the
   card choice actually changes). Design conversation pending before further
   tarot UI work.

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
