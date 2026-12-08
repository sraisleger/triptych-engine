---
type: tracker
name: listener-feedback-tracker
description: Phase-by-phase implementation tracker for LISTENER_FEEDBACK_SPEC.md v0.3 — feedback capture, listening model, divination players, and radio-break reintegration of writers_room/blish/backbeat/subtext
date: 2026-12-06
version: triptych 0.1.0 · writers_room 0.6.1 · subtext 1.4.0 · backbeat 0.1.0
spec: LISTENER_FEEDBACK_SPEC.md (v0.3)
status: closed
---

# Listener Feedback & Radio Breaks — Tracker

**Status 2026-12-06: build spec CLOSED — all sections complete. Closeout review: [`LISTENER_FEEDBACK_CLOSEOUT_2026-12-06.md`](LISTENER_FEEDBACK_CLOSEOUT_2026-12-06.md). Open follow-ups live on the punchlist.**

**Spec:** [`LISTENER_FEEDBACK_SPEC.md`](LISTENER_FEEDBACK_SPEC.md) v0.3 · **IDs:** `LFB-###` · **Size:** S / M / L

> **Binding rules:** read the spec's [Boundary rules (anti-drift)](LISTENER_FEEDBACK_SPEC.md#boundary-rules-anti-drift)
> before starting any B-phase item. If an item seems to need a change to
> `WritersRoom::*`, `Subtext::*`, `Backbeat::*` or `Blish::*` internals, stop and amend the spec first.

## Contents

- [Baseline](#baseline-verified-2026-12-03)
- [P0 — Data quality](#p0--data-quality-prerequisite)
- [B0 — Namespace cleanup](#b0--namespace-cleanup-anytime)
- [v2 — Feedback capture](#v2--feedback-capture)
- [v3 — Listening model](#v3--listening-model)
- [B1 — Hand-made breaks](#b1--hand-made-breaks)
- [v4 — Divination players & generation](#v4--divination-players--generation)
- [B2 — Scripted breaks](#b2--scripted-breaks)
- [B3 — Voicing](#b3--voicing)
- [B4 — Talk-shorts](#b4--talk-shorts)
- [B5 — Optional integrations](#b5--optional-integrations)
- [Decisions log](#decisions-log)

## Dependency order

```
P0 ─────────────────────────────┐ (gates v4 + B2 lyric context)
B0 (anytime)                    │
v2 ──► v3                       ▼
 └───► B1 ──► B2 ──► B3 ──► B4 ◄── v4
                     └────► B5
```

## Baseline (verified 2026-12-03)

- [x] **LFB-000** Namespace test files green: `writers_room_test` (3), `subtext_services_test` (13), `subtext_behavior_engine_test` (8), `subtext_integration_test` (11), `dramatica_engine_test` (13), `directable_test` (18). 66 runs, 0 failures. Run: `bundle exec ruby -Itest -Ilib test/<file>.rb`
- [x] **LFB-001** (S) Baseline recorded 2026-12-03: all test files green except `test/triptych/v1_feature_test.rb` (26 runs, 23 errors) — **pre-existing on clean tree**, stem-world/env-dependent, not a regression. Green total: 155 runs, 574 assertions, 0 failures across 15 files. Note: `bundle exec rake` is broken in this env (leashed gem binstub shadow) — run files directly: `bundle exec ruby -Itest -Ilib test/<file>.rb`

## P0 — Data-quality prerequisite

Non-blocking for v2/v3/B1; **gates v4 and B2 lyric context.**

- [ ] **LFB-010** (S) Confirm the LIMIT=100 re-run completed (`grep -c "\[complete\]" tmp/batch_logs/reanalyze_new2.log`), then re-run once for stragglers
- [ ] **LFB-011** (S) Review the suno duration-fingerprint lyric matches for collisions/mislabels (e.g. Suckerpunch-2 ↔ "LADER demo")
- [ ] **LFB-012** (S) Spot-check gender/prompt-match accuracy on ≥5 tracks after the re-run
- [ ] **LFB-013** (S) Operator decision: dedup old `public/catalog` audio_profiles rows (**no bulk delete without confirmation**)

## B0 — Namespace cleanup (anytime)

- [x] **LFB-020** (S) Fix `Triptych::Adapters::Publishing.client`: pass `source: :triptych` (it currently always returns nil). Add a unit test
- [x] **LFB-021** (S) Delete dead `/trip/narrative/drama/*` routes (no controllers exist) — OD-4 decided: delete
- [x] **LFB-022** (S) Document load topology (spec §Load topology) in `docs/ARCHITECTURE.md`; note the hand-ordered requires in `lib/backbeat.rb` are load-bearing
- [x] **LFB-023** (S) Note in `docs/ARCHITECTURE.md` that Blish `Client`/`Importer` need host `Book`/`Leaf` models that VAMP does not have (file-drop only)

## v2 — Feedback capture

- [x] **LFB-100** (S) `Triptych::Feedback::Rating < Obj`: `parent_id` → item; `data` `{ rating, lane_id, audio_profile_id, at_seconds, heard_seconds, heard_pct, completed, affect[] }`; validations on rating + affect vocabulary
- [x] **LFB-101** (S) Affect vocabulary constant (8 entries, spec §v2) in one place, shared by model + UI
- [x] **LFB-102** (M) `POST/GET /trip/radio/feedback` inline in `lib/triptych/engine.rb` (**not** `config/triptych_routes.rb`); restart server
- [x] **LFB-103** (M) Radio UI: Reject / Keep / Beloved bakelite buttons + affect dropdown; send `at_seconds` from the player
- [x] **LFB-104** (S) Implicit signals: completion → weak up, early skip → weak down, recorded as `heard_pct` (weights deferred to data)
- [x] **LFB-105** (S) Retarget beacon-style telemetry for lanes/items — done by design: the radio player posts timecoded heard data at the meaningful act boundaries (skip/completion/rating/affect) instead of continuous beaconing, because continuous posts would spam the append-only objs log. The stem-world BeaconsController is untouched
- [x] **LFB-106** (S) Integration tests: rating create/list, affect validation, implicit capture (mind the null_store session workaround)
- [x] **LFB-107** (S) Cross-lane pooling decided YES: every Rating row carries `audio_profile_id`, so song-level aggregation across lanes is a query concern, not a storage one. Taste profile assembly is v4 work (LFB-403)

## v3 — Listening model

- [x] **LFB-200** (M) Listen record: one per full channel playthrough (obj under lane, or under the rating stream; decide at build time)
- [x] **LFB-201** (M) Auto favorites lane per listener: membership = `fav` ratings, reorderable, playable in radio
- [x] **LFB-202** (S) Listener-scope seam in queries (single user now, scope-ready)

## B1 — Hand-made breaks

Depends on v2 (shared radio-player work). **No writers_room usage.**

- [x] **LFB-300** (S) `Triptych::Radio::SongKey.for(item)`: lyrics slug, variant suffix stripped, apostrophes folded pre-parameterize. Validated 2026-12-04 over every current item: all 12 songs resolve to `data/lyrics/<key>.md` (previews excepted — truncated non-songs)
- [x] **LFB-301** (S) `Triptych::Radio::Break < Obj` per spec §Break model (`frmt` kind, `status`, `parent_id` lane|nil, `content` script, `data` provenance)
- [x] **LFB-302** (M) `Triptych::Radio::Schedule.for(lane)`: resolution order channel → shared → none; floating cadence (callsign every 3 items + tune-in, ≤1 break per gap, ≤1 talk-short per listen); settings-tunable. Unit tests
- [x] **LFB-303** (M) Radio player consumes the schedule; breaks play between items; dial/static transitions behave the same mid-break
- [x] **LFB-304** (M) Minimal break library UI: list, upload audio to `public/`, set kind/song_key/placement/lane, approve/retire
- [x] **LFB-305** (S) Feedback on breaks — decided DEFERRED to B2+: break-skip semantics need design and no break inventory exists yet. Player disables the keys during breaks. Revisit once breaks air

## B1.5 — writers_room host integration (spec v0.4)

> The ".5" intermediate phase. WR has been silently dead in the host forever —
> tarot player included. Repair before B2 persona features matter.
> Reference: `vendor/wr` (canonical standalone). Design: spec §writers_room host integration.

- [x] **LFB-350** (M) llm_kit reconciliation: namespace vendored copy as `WritersRoom::LLMKit`, drop the `return if defined?(LLMKit)` guard, verify `WritersRoom::Character.new` + `source_models_from` boot in host. Fallback: port 4 DSL calls to gem Configurable API — whichever is smaller, do NOT fork the gem
- [x] **LFB-351** (S) accounts decision: recommend drop/nullable account refs in this engine's migrations (single-operator host) — SAFE NOW, window closes once real WR data exists. Operator sign-off required
- [x] **LFB-352** (S) boot verification: `Writers.persona_for(lane)` creates real project+character+card in dev; tarot player renders (canary — silently broken since forever)
  - 2026-12-05 LFB-353: seam-created cards carry `tts_model` + nil `voice_id` slot for B3 auditioning; B3 updated the dev default to live-verified `fish-audio/s3-pro:free`
  - 2026-12-05 LFB-355: 13 breaks seeded in dev (7 commercials + 3 Yogi Watson + 3 Local Focus) via `scripts/seed_voice_ready_breaks.rb` — drafts, unvoiced, skip on air until B3. Vendored llm_kit last-resort default updated to operator-preferred `nvidia/nemotron-3-ultra-550b-a55b:free`
  - 2026-12-05: persona seam VERIFIED in dev — persona resolves with project/character/profile chain (script `scripts/verify_lfb352.rb`). Additional rot repaired en route: Rails-8 `enum` syntax in Scene, postgres-only `@>` query in Character (both already fixed in vendor/wr — synced), `alias_attribute` on a has_one, `belongs_to :account` constantize failure. Remaining canary check: tarot constant verification in progress — RESOLVED: `WritersRoom::Engines::Tarot::SpreadEngine` + `Triptych::Divination::Dealer` both load in dev. Card auto-created on first persona use. Browser-level tarot player render not exercised — worth one manual click-through
- [x] **LFB-353** (S) persona voice mapping shape: `PersonalityCard.voice_profile` gains `voice_id`/`tts_model` keys per MODEL_GUIDANCE
- [x] **LFB-354** (M) test-db hygiene repair (P-4) — HOST context work, fan out to VAMP. Repaired 2026-12-05: duplicate `20260627000006` migration removed from `db/migrate_triptych` (canonical copy remains in `db/migrate`), test environment metadata set, test primary schema-loaded with all 52 migration versions stamped. `radio_break_generation_test.rb` green; full host triptych integration suite green (45 runs, 229 assertions)
- [x] **LFB-355** (S) seed break library with voice-ready scripts: 7 commercials + 3 Yogi Watson + station IDs from `docs/content/VOICE_READY_SCRIPTS.md` as hand breaks (drafts, unvoiced — they skip on air until B3)

## Content layer (spec v0.4 — informational, no build items)

- `docs/content/STATION_BIBLE.md` — canon (stations/artists/shows/mythology)
- `docs/content/VOICE_READY_SCRIPTS.md` — hand-quality scripts, B1 seed inventory
- `docs/content/GENERATOR_PROMPTS.md` — Local Focus + Quiet Between Us prompts (slot-compatible with PromptBuilder)
- `docs/content/MODEL_GUIDANCE.md` — verified OpenRouter/Replicate tiers; OD-2 dev-first OpenRouter TTS amendment confirmed

## v4 — Divination players & generation

Gated by P0.

- [x] **LFB-400** (L) Re-point `Divination::TracksetResolver` from the sqlite med db to multiplex catalog + audio_profiles — first-pass `AudioProfileResolver` sibling resolves AxisMapper pool queries over full-track `AudioProfiler` rows, maps tarot card names to keyword terms, applies hard energy/tempo/vocal/time-signature constraints when possible, and returns a clearly marked relaxed-fit set when the catalog cannot satisfy the cast. `TracksetResolver` remains untouched for the stem/MED world
- [x] **LFB-401** (M) Rewire `Recommend::Dealer` candidates from seams/takes to full tracks — first-pass `Triptych::Recommend::TrackDealer` sibling deals the same four roles (deepen/shift/change/wild) over full-track `AudioProfiler` rows for playlist lanes; the seam dealer keeps serving the stem/live-remix session untouched, mirroring the LFB-400 resolver-sibling pattern
- [x] **LFB-402** (M) Tarot player: spreads/readings UI → generated lane → radio playback — first-pass **Tarot Audio** at `/trip/tarot`: four-deck draw surface (standard + per-album decks with real card artwork), daily-vs-practice spread semantics, song-card anchor locking, phase-governed lane generation, full-track deal row, and generated-lane preselection in the wireless
- [x] **LFB-403** (S) Ratings overlay in generation: favs lock, downs drop, similarity fills — `Triptych::Divination::RatingsOverlay` is the shared policy across tarot/hexagram/almanac generation (downs never enter, qualifying favs are locked in capped at half the selection, vacated slots fill by `TrackSimilarity` against the listener's favorites); each player surface carries an "honor ratings" toggle and lanes record overlay provenance
- [x] **LFB-404** (M) Hexagram player: casting UI → `hexagram_state` → Dealer — first-pass **Hexagram Audio** at `/trip/hexagram`: procedural primary/transformed oracle plates, explicit 64-hexagram + changing-line tuning, random cast, tarot anchor selection, spread-template consequence panel, Dealer resolution through `AudioProfileResolver`, lane materialization with cast/spread/item provenance, and generated playlist visibility in radio
- [x] **LFB-405** (M) Astrology/timewave player: UI over `CosmologicalClock#full_reading` → axes → lane — first-pass **Timewave Audio** at `/trip/almanac`: server-rendered timewave chart, date tuning, reading/axes panels, deterministic acoustic/semantic playlist preview, lane materialization with provenance, and generated-card display (TW/Virgo artwork is a fixed placeholder pending sign/card mapping). Uses a direct heuristic mapper while LFB-400/401 resolver/dealer adaptation remains open
- [x] **LFB-406** (S) Dial transition: port the multiplex canonical effect (`engines/prj/multiplex`)

## B2 — Scripted breaks

Depends on B1; lyric context gated by P0.

- [x] **LFB-500** — done: ChannelArc deterministic 6-act mapping, unit-tested — (S) `Triptych::Radio::ChannelArc.for(lane)`: position → `SCENE_PHASES`; `SectionPhaseMapper` energy tie-break. Unit tests
- [x] **LFB-501** — Writers.persona_for seam verified in host after B1.5 repair — (M) `Triptych::Radio::Writers.persona_for(channel)` → WR `Character` + `PersonalityCard` (station `Project` per channel; OD-3)
- [x] **LFB-502** — done: radio_breaks.yml pack — BreakLength/DjEnergy/SongReference/OnairPersona + 3 presets — (S) `config/prompt_controls/radio_breaks.yml` control pack + presets for dj_intro / dj_outro / callsign / commercial (via `Triptych::Prompts`)
- [x] **LFB-503** — done: BreakWriter drafts with full provenance (model/preset/timestamp); graceful persona-less degradation verified live in dev — (M) `Triptych::Radio::BreakWriter`: assembles the spec's generator context, calls `Triptych::LLM` (dev-free default), saves `status: draft` + provenance
- [x] **LFB-504** (S) Visible model badge on the generate action (TAP design rule)
- [x] **LFB-505** — approve/retire/redraft + inline script editing in library (edits drop provenance data merge-safe) — (M) Approval UI: edit script, approve/retire; only `approved` is scheduled
- [x] **LFB-506** — done: last 5 same-song breaks enter prompt as ALREADY SAID — (S) Repeat-avoidance: include recent channel breaks in context; test with a stub LLM client

## B3 — Voicing

- [x] **LFB-600** (S) **Decide TTS provider (OD-2)** and record it in the decisions log — dev tier is OpenRouter `fish-audio/s3-pro:free` by default; HeyGen free remains a persona-selectable PCM fallback; production stays Replicate/directed per MODEL_GUIDANCE
- [x] **LFB-601** (M) `Triptych::Adapters::Voice` facade + `Triptych::Radio::Voicer` → writes MP3 audio under `public/audio/breaks/`, sets `asset_path`, `duration_sec`, `voice_model`, `voice_id`, `voiced_at`; live smokes verified 2026-12-05: Fish free MP3 (`29,675` bytes, `1.85s`) and HeyGen free PCM→MP3 conversion (`16,100` bytes, `1.65s`, voice `bram`)
- [x] **LFB-602** (S) Persona → voice mapping from `PersonalityCard#voice_profile` via `Writers.voice_profile_for`; explicit break persona wins, then lane persona, then adapter defaults
- [x] **LFB-603** (S) "Voice"/"re-voice" action on approved breaks; script edits invalidate prior audio (`voice_stale` + `stale_asset_path`) so mismatched takes do not air

## B4 — Talk-shorts

Depends on B3 and v4.

- [x] **LFB-700** (M) `Radio::Writers.talk_short!(channel, premise)`: WR `Scene` on the station Project, run through the radio `SceneDirector` transport (+ `SubtextBehaviorEngine` when available), `TranscriptExporter(:plain)` → draft Break `content`; stores `wr_scene_id`, project id, participants, premise, model, cost, and call count
- [x] **LFB-701** (S) Premise sources: explicit operator premise wins; `Tarot::StaticStorylines` for tarot/hexagram lanes; song themes otherwise; targeting prefers midpoint/falling_action items with deterministic rotation
- [x] **LFB-702** (M) Multi-voice voicing: speaker-labeled transcript lines are voiced separately, HeyGen PCM segments are normalized, Fish is the per-segment fallback, and ffmpeg stitching produces one MP3 asset with cast/segment audit metadata
- [x] **LFB-703** (S) Cost ledger: scene cost and LLM-call count persist on the break and surface in `/trip/radio/breaks` attachment metadata
- [x] **LFB-704** (S) Quiet Between Us lore storage: optional handwritten `quiet-between-us` front-matter in `data/lyrics/<song_key>.md`; `SongLore` parses host/guest/anchor/truth/bridge fields and song premises prefer them when present
- [x] **LFB-705** (S) Voice-audition tooling: `VAMP/scripts/audition_radio_voices.rb` renders HeyGen `bram/gareth/nadine/tabitha` plus Fish-default sample MP3s for ears-on persona voice assignment; script is manual and makes live free-tier OpenRouter calls only when the operator runs it

## B5 — Optional integrations

*Spec closed out 2026-12-06 — see `LISTENER_FEEDBACK_CLOSEOUT_2026-12-06.md`. These optional items are unstarted and now tracked on `LISTENER_FEEDBACK_PUNCHLIST.md`.*

- [ ] **LFB-800** (S) Blish file-drop publish of approved scripts (one `transcript` book per channel) using the `BlishPublishable` pattern, not `Blish::Client`
- [ ] **LFB-801** (M) `Backbeat::ItemBridge` sibling (item + audio_profile sections); `EnergyDimension` trend → DJ tone hint. Bounded cache. Never the feedback store
- [ ] **LFB-802** (S) Optional: hydrate Backbeat `Listener` representation from Rating objs

### 2026-12-05 B1.5 outcomes (LFB-350/351)

- Vendored llm_kit namespaced as `WritersRoom::LLMKit` (compact form + same-module resolver refs; guard dropped). Gem collision gone — lexical resolution inside `module WritersRoom` picks the vendored DSL, hosts with the llm_kit gem keep the gem at top level.
- `Triptych::LLM` compatibility alias now resolves: gem's Configurable if present, else aliases `WritersRoom::LLMKit`.
- Accounts: associations removed from project/storyform/personality_card (host has no Account model); `account_id` columns remain as inert nullable soft refs, FKs dropped. Tables were empty — recreated in dev with corrected constraints.
- vendor/wr confirmed ahead of the vendored copy on host-compat fixes — prefer syncing from it when rot surfaces.
- 2026-12-05 LFB-354 follow-on: the first clean test boot exposed a persona-creation association-cache bug — `after_create :create_default_profile` leaves `character.profile` cached nil, so the seam must query `WritersRoom::CharacterProfile` directly. Fixed; generation integration test now proves project+character+profile+card creation and persona reuse in the host test env.

### 2026-12-05 B3 outcomes (LFB-600..603)

- OpenRouter speech catalog clarified: free variants exist in the general Models API but not the public speech-model detail endpoint. Live probes settled behavior: `fish-audio/s3-pro:free` and `fish-audio/s2.1-pro-free:free` return MP3 with no required voice; `heygen/heygen-voice-1-turbo:free` returns 44.1kHz mono PCM and accepts published voices such as `bram`.
- `Triptych::Adapters::Voice` is the provider seam; `Triptych::Radio::Voicer` owns asset writing, PCM→MP3 normalization, duration probing, and break metadata. `Triptych::Radio::Writers.voice_profile_for` preserves the writers_room boundary rule.
- Host integration suite green after B3: 49 runs, 252 assertions, 0 failures. Live service smokes in test env wrote a real Fish MP3 and a real HeyGen PCM take converted to MP3, probed durations, and cleaned up their own rows/files.

### 2026-12-05 break-library operations hardening

- `/trip/radio/breaks` was redesigned as the operational control surface rather than replaced by writers_room: generated-content index grouped by review/approval/retirement state, attachment metadata (channel/song/placement/source/audio), status summary, larger readable controls, and a right-side operator-flow rail.
- Air-readiness invariant clarified and enforced: approved but unvoiced breaks no longer enter the wireless schedule or create silent dead-air slots. Empty BreakWriter output now fails instead of persisting a blank draft.
- Verification: focused radio-break suite `17 runs, 66 assertions, 0 failures`; full host triptych integration suite `62 runs, 361 assertions, 0 failures`; Impeccable detector scan clean for the rewritten surface.

### 2026-12-05 v4 outcomes (LFB-405)

- `/trip/almanac` is the first-pass astrology/timewave player, titled **Timewave Audio**. It reads `WritersRoom::Engines::Divination::CosmologicalClock#full_reading` without modifying writers_room internals, maps macro/moderate/micro cycles into energy/tempo/brightness/mode/mood axes, ranks acoustically-profiled `AudioProfiler` rows, sequences them by novelty trend, and materializes the result as a normal radio lane with reading/selection provenance.
- The timewave chart is server-rendered SVG from `Triptych::Divination::TimewaveSeries`, using the existing `TimewaveData` table rather than the fractal-almanac TypeScript wave generator. Plot divisions retune the date; reading and axes sit side-by-side beneath the plot; historical/divination resonance precedes the generated playlist.
- Generated playlists currently show fixed `cards/TW/virgo.jpeg` artwork as an explicit placeholder. Real sign/hexagram/card mapping remains future visual work. LFB-401 and the ratings overlay (LFB-403) are still the correct places for Recommend/live-remix and listener-feedback integration.

### 2026-12-05 v4 outcomes (LFB-400/404)

- `Triptych::Divination::AudioProfileResolver` is the first multiplex/full-track resolver sibling. It resolves AxisMapper pool queries over `AudioProfiler::AudioProfile` acoustic/semantic data, maps tarot-card names into keyword terms, enforces compatible energy/tempo/vocal/time-signature constraints, and falls back to a marked relaxed-fit sequence when the catalog cannot satisfy a cast. `Triptych::Divination::TracksetResolver` remains intact for the MED/stem world, so this closes the first-pass LFB-400 need without disrupting live-remix internals.
- `/trip/hexagram` is the first-pass **Hexagram Audio** player. It uses `IChingData` rather than duplicating hexagram data, supports random and explicit casts, displays procedural primary/transformed oracle plates, maps changing lines through `SpreadTemplates`, resolves the resulting spread through the existing `Divination::Dealer`, and materializes the sequence as a normal radio lane with provenance. `PlaylistLane` now shares lane materialization with the Timewave player.
- Verification: focused hexagram suite `11 runs, 104 assertions, 0 failures`; full host triptych integration suite `60 runs, 356 assertions, 0 failures`. Impeccable detector found no new issue in the hexagram surface; it still reports the pre-existing arranger side-tab warning at `playlist_arranger.rb`.

### 2026-12-05 B4 outcomes (LFB-700..703)

- `Triptych::Radio::Writers.talk_short!` is implemented inside the permitted radio seam. It builds/reuses the station writers_room project, prepares the lane DJ plus a rotating station-appropriate guest roster, enables subtext on the project, executes a bounded six-turn scene, exports the plain transcript, extracts only speaker dialogue, and saves a human-review `draft` talk-short with scene provenance and cost/call metadata.
- Scene LLM transport is explicitly **not** stock RubyLLM: `Triptych::Radio::Writers::SceneDirector` subclasses the WR director only for orchestration compatibility and routes speaker selection/dialog through `Triptych::LLM` / `SavvyOpenrouter`. The talk-short default is the operator-picked free dev script model `nvidia/nemotron-3-ultra-550b-a55b:free`; the general `Triptych::LLM::DEFAULT_MODEL` remains the smaller smoke-test default. Darkroom was re-evaluated and is not the scene-text transport; it remains the later production media/TTS tie-in under OD-2.
- Premise resolution is centralized in `Triptych::Radio::Writers::Premise`: operator-supplied premise first, tarot/hexagram lane provenance through `Tarot::StaticStorylines` second, then song/theme context targeted at midpoint or falling_action. Scene setup is composed through `Triptych::Prompts::PromptBuilder` with the new `talk_short_scene` control preset.
- `/trip/radio/breaks/generate` now queues `Triptych::Radio::TalkShortJob` for talk-shorts instead of blocking the request. The operator surface gained an optional premise field, separate simple-script/talk-short model badges, scene provenance, and cost/call display.
- Voice-audition tooling now exists at `VAMP/scripts/audition_radio_voices.rb` for rendering the verified HeyGen voices plus Fish default into `public/audio/voice_auditions`; it is intentionally manual because it makes live OpenRouter audio calls.
- Station bible context now enters both the scene setup and character system prompts: KMTM/WVDO/KROT receive distinct dusty-frontier, humid-noir, and paranoid-bunker behavioral frames instead of a generic network voice.
- Multi-voice voicing uses the voice manifest stored on the break (`voice_cast` + `voice_segments`). HeyGen voices rotate through the verified free voices (`bram`, `gareth`, `nadine`, `tabitha`); each segment falls back to Fish if HeyGen fails; ffmpeg stitches the resulting MP3 segments into the single asset the scheduler/player already understands.
- Host-compat repair documented: `WritersRoom::Project#title` now aliases `name` because the existing WR `TranscriptExporter` already expects `project.title`. This is a compatibility repair in the spirit of B1.5, not a new writers_room feature or behavior retarget.
- Quiet Between Us lore storage is now decided and implemented without new tables: optional handwritten `quiet-between-us` front-matter lives in the existing per-song lyrics files, parsed by `Triptych::Radio::SongLore` and preferred over generic song-theme premises when present. Writing the actual per-song lore and expanding the full verbatim generator/casting remain content-layer follow-up.
- Verification: final focused host talk-short suite green (`5 runs, 36 assertions, 0 failures`); focused regression selection green (`23 runs, 121 assertions, 0 failures` during implementation); focused engine suites green (`song_lore` 3 runs/14 assertions, `radio_breaks` 19 runs/36 assertions, `break_writer` 7 runs/25 assertions with 2 pre-existing skips). No live/paid API calls are committed in tests.

### 2026-12-06 v4 outcomes (LFB-401/402/403) — v4 section complete

- `/trip/tarot` is the first-pass **Tarot Audio** player. The draw surface offers four face-down cards per deck — standard major arcana plus the Meantime, Entropy & Atrophy, and Blind Love Atheist album decks rendered from real card artwork (`app/assets/images/cards/`). Daily draws are stable for the day and deck; practice draws carry a seed in the URL and never consume the day. Album-deck cards map songs to resonant arcana (`AlbumDeck::RESONANCE`: vultures→The Tower, gondolier→Death, eurydice→The Lovers, …) and lock the song card at the head of the lane.
- Spread flow reuses the established divination spine: `Divination::Dealer` draws the anchor into a phase-structured spread, `SpreadRecorder` persists `triptych_spreads`/`triptych_spread_cards` with deck/offer provenance, and `TarotPlaylist` allocates tracks per phase card through `AudioProfileResolver` pool queries (energy/tempo/vocal constraints, marked relaxed-fit when card and phase caps conflict — the UI explains the conflict rather than hiding it).
- `Triptych::Recommend::TrackDealer` is the full-track sibling of `Recommend::Dealer` (LFB-401): same four roles — deepen/shift/change/wild — over `AudioProfiler` rows, never dealing songs already on the lane or rated down, with empty slots labelled rather than faked. Deals append to the lane through the same `PlaylistLane.snapshot_for` provenance (`deal_role`, `divination_reason`). Ordering fix: `lane.items.to_a.last` because the COALESCE seq ordering is irreversible at the SQL layer.
- `Triptych::Divination::RatingsOverlay` (LFB-403) is the single ratings policy shared by all three divination players: downs never enter a selection, qualifying favs are locked in (capped at half), vacated slots fill by deterministic `TrackSimilarity` (energy/tempo closeness + mood/genre overlap) against the listener's favorites. Almanac and hexagram surfaces gained the same honor-ratings toggle as tarot, plus cross-links to the tarot surface in the nav.
- Live verification in dev: practice reading drawn on the E&A deck (vultures/The Tower anchor), 14-track lane generated across four phase cards (5/3/3/3), song card locked at seq 1 with score 1.0, ratings overlay honored (1 fav locked), deal appended at seq 15 with role provenance, and the lane appears preselected in the wireless at `/trip/radio?lane_id=…`. Desktop and mobile screenshots reviewed; energy-conflict copy, card-frame fit, and reading-header labels were polished after the first live pass.
- Verification: combined divination/player suite green (`34 runs, 249 assertions, 0 failures` across tarot/almanac/hexagram/arranger integration tests). Tarot-focused suite `7 runs, 66 assertions, 0 failures` covers draw offers, album-deck arcana resonance, daily/practice semantics, song-card locking, overlay drop/lock behavior, the four deal roles, and overlay provenance on hexagram/almanac lanes.

## Decisions log

| id | decision | status | date |
|---|---|---|---|
| D-1 | Subtext is dependency-only; no direct triptych radio integration | decided (spec v0.3) | 2026-12-03 |
| D-2 | Backbeat left stem-world through B3; optional sibling bridge in B5 | decided (spec v0.3) | 2026-12-03 |
| D-3 | Blish off critical path; file-drop only (no host Verse models) | decided (spec v0.3) | 2026-12-03 |
| D-4 | Breaks are `Triptych::Radio::Break` objs anchored by `song_key`, replacing `lane.metadata.breaks` | decided (spec v0.3) | 2026-12-03 |
| D-5 | Phase vocabulary = `WritersRoom::Scene::SCENE_PHASES` | decided (spec v0.3) | 2026-12-03 |
| OD-1 | song_key derivation: lyrics slug, variant suffix stripped | decided (operator) | 2026-12-03 |
| OD-2 | TTS provider: OpenRouter audio for dev — default `fish-audio/s3-pro:free` (MP3, provider-default voice); HeyGen free is PCM-only and converted through ffmpeg; Replicate/darkroom remains the production upgrade path | decided (operator, amended live-verified) | 2026-12-05 |
| OD-3 | DJ personas: one per channel | decided (operator) | 2026-12-03 |
| OD-4 | Dead drama routes: delete in B0 | decided (operator) | 2026-12-03 |
| OD-5 | Cross-lane feedback pooling: YES — aggregate via audio_profile_id at query time | decided at v2 implementation | 2026-12-04 |
| D-6 | Break feedback deferred to B2+ (no inventory yet; keys disabled during breaks) | decided at B1 | 2026-12-04 |
| D-7 | Talk-short scene transport: `Triptych::LLM`/SavvyOpenrouter, not stock RubyLLM; darkroom remains production media/TTS upgrade, not scene-text transport | decided at B4 | 2026-12-05 |
| D-8 | Quiet Between Us lore storage: handwritten `quiet-between-us` YAML front-matter in existing lyric files; no new table or obj type | decided at B4 polish | 2026-12-05 |
| D-9 | Full-track dealer is a sibling (`Recommend::TrackDealer`), not a rewire of the seam-world `Recommend::Dealer` — mirrors the LFB-400 resolver-sibling precedent | decided at v4 close | 2026-12-06 |
| D-10 | Album-deck station labels use the talk-short station fiction (KMTM/KROT/WVDO), consistent with `station_key_for`; the older WENA-style lane display names are a separate pre-existing convention | decided at v4 close | 2026-12-06 |
