---
type: spec
name: listener-feedback-playlist-generation
description: Multi-player listening experiences, feedback capture, feedback-driven playlist generation, and radio-break reintegration of the writers_room/blish/backbeat/subtext namespaces — inventory-first design leaning on existing triptych machinery
date: 2026-12-03
version: 0.4
software: triptych 0.1.0 · writers_room 0.6.1 · subtext 1.4.0 · backbeat 0.1.0
status: active
supersedes: LISTENER_FEEDBACK_SPEC_v0.1_draft.md
tracker: LISTENER_FEEDBACK_TRACKER.md
---

# Listener Feedback & Playlist Generation — Spec v0.4

**Tracker:** [`LISTENER_FEEDBACK_TRACKER.md`](LISTENER_FEEDBACK_TRACKER.md)

## Contents

1. [Changes in v0.3](#changes-in-v03)
2. [Vision: a system of players](#vision-a-system-of-players)
3. [Existing machinery inventory](#existing-machinery-inventory--revive-refurbish-adapt)
4. [The channel model](#the-channel-model-corrected)
5. [v2 — feedback capture](#v2--feedback-capture-next-build)
6. [v3 — listening model](#v3--listening-model)
7. [v4 — divination-driven generation](#v4--divination-driven-generation)
8. [Namespace reintegration — writers_room / blish / backbeat / subtext](#namespace-reintegration--writers_room--blish--backbeat--subtext)
9. [Radio breaks — model and build phases](#radio-breaks--model-and-build-phases)
10. [Data-quality prerequisite](#data-quality-prerequisite-non-blocking-required-before-v4-counts)
11. [Open questions](#open-questions-carried-forward)

## Changes in v0.3

These come from a deep read of the four namespaces on 2026-12-03, against the code.

- **New:** [Namespace reintegration](#namespace-reintegration--writers_room--blish--backbeat--subtext)
  and [Radio breaks](#radio-breaks--model-and-build-phases) replace the single
  inventory row.
- **Correction:** the hexagram and astrology/timewave players are **not
  greenfield**. `WritersRoom::Engines::Divination` already has `IChingData`,
  `HexagramMapping`, `CosmologicalClock`, `CycleData` (astrological ages),
  `TimewaveData` and `HistoryData`.
- **Correction:** the tarot `SpreadEngine` behind `Triptych::Divination::Dealer`
  is the writers_room one (`Triptych::Narrative::Engines::Tarot::SpreadEngine`).
  The tarot player already depends on writers_room.
- **Correction:** `objs` has no `metadata` column; payloads live in `data`
  (JSON) and `settings`. Shapes below use `data`.
- **Correction:** the divination phase vocabulary is
  `opening / rising_action / midpoint / climax / resolution`. This is
  `WritersRoom::Scene::SCENE_PHASES` minus `falling_action`.
- **Replaced:** the reserved `lane.metadata.breaks` array becomes a
  `Triptych::Radio::Break` obj anchored to songs (see [break model](#break-model)).

## Changes in v0.4

From the 2026-12-04/05 sessions: B0–B2 built, the writers_room host-integration
rot discovered and diagnosed, and the TPP-ESS content layer extracted from the
operator's Gemini design conversation.

- **New:** [writers_room host integration — phase B1.5](#writers_room-host-integration--phase-b15).
  The tarot player and all WR-dependent machinery have been silently dead in
  the host since forever; this phase is the repair.
- **New:** [Content layer](#content-layer-tpp-ess) — the station fiction,
  voice-ready scripts, generator prompts, and verified model routing now live
  in `docs/content/`.
- **Amendment proposed:** OD-2 (TTS provider) — verified research now favors
  **Replicate** for voicing (inline acting cues, voice cloning) with OpenRouter
  retained for scripts. See `docs/content/MODEL_GUIDANCE.md`. Awaiting operator
  confirmation.
- **Schema directive recorded:** no new migrations inside this shifting dev
  environment without exhausting the general schema first — objs/conxs/locs/
  events/msgs cover every remaining spec need. See
  `docs/SCHEMA_INVENTORY_2026-12-05.md` §9.

## Vision: a system of players

The wireless is not one player but a family of listening experiences, all
feeding the same feedback stream:

1. **Tombstone radio** (`/trip/radio`, shipped): channel-surfing the lanes.
2. **Tarot divination player**: the spread machinery ALREADY EXISTS
   (`lib/triptych/divination/`, spreads/readings controllers, and the
   writers_room tarot engine underneath). It needs refurbishment, not reinvention.
3. **Hexagram (i-ching) player**: the dealer already accepts a
   `hexagram_state` parameter. The data and mapping layer exists in
   writers_room (`IChingData`, `HexagramMapping`, `Dramatica::Integration::IChingBridge`).
   **Only the casting UI is missing.**
4. **Astrology/timewave player**: `WritersRoom::Engines::Divination::CosmologicalClock`
   already produces a dated reading (macro: platonic year/astrological age,
   moderate: season/timewave novelty, micro: day hexagram). **REVIVE: the
   player is a UI over `CosmologicalClock#full_reading`.**
5. **Dashboard canvas**: spec'd independently (different prototype port).
6. **Biofeedback**: end-of-spec luxury. Nothing exists in the namespace
   (no hrv/heart-rate/sensor code). Deferred unless a cheap input
   emerges.

## Existing machinery inventory — revive, refurbish, adapt

**Do not rebuild these. Adapt them.**

| machinery | state | verdict |
|---|---|---|
| `Divination::Dealer` / `AxisMapper` / `TracksetResolver` | complete pipeline: spread → musical axes → track pool query. Suits→domains, reversal inversions, phase constraints (opening/rising_action/midpoint/climax/resolution), hexagram_state param. Spread generation is delegated to the writers_room tarot `SpreadEngine` | **REVIVE**, but `TracksetResolver` queries the old sqlite media db of stems/works (`Triptych.config.med_db_path`). Adapt resolution to the multiplex catalog + audio_profiles. This is the core adaptation work. |
| `Recommend::Dealer` | 4-slot next-track roles (deepen/shift/change/wild) with phase weighting | **ADAPT**: the slots are exactly what a generated playlist sequence needs. Rewire candidates from seams/takes to full tracks |
| `FeedbackEvent` model | kinds: like boost bail hold skip mood_mismatch energy_high energy_low instrument_highlight, but FK'd to session/seam/take (stem world) | **REFURBISH**: the vocabulary is right (bail/skip are the weak negatives; mood_mismatch anticipates emoji tagging). Needs a parallel or retargeted home for playlist-item feedback |
| `BeaconsController` | monotonic playhead telemetry + implicit feedback on section change; also fires `Backbeat::SessionBridge#on_section_change` | **ADAPT**: the pattern is correct for radio listening telemetry; retarget at lanes/items |
| spreads/readings/song_readings UI + controllers | tarot spread drawing + reading views live at `/trip` | **REVIVE**: the divination player is mostly wiring these to playback |
| `Playlist::Composer` / `AlbumComposer` | m3u8/HLS segment composition for spliced stems | **LEAVE**: belongs to the stem world; full-track lanes don't need segment composition |
| writers_room / blish / backbeat / subtext | all present, siblings of `lib/triptych/`; 66 namespace tests green | **SEE [Namespace reintegration](#namespace-reintegration--writers_room--blish--backbeat--subtext)**. Each namespace has its own role and verdict there. |

## The channel model (corrected)

Lanes are not just playlists. They are **radio channels**: each carries the
SAME song-set sequenced differently, so each album-length sequence tells a
different story and has its own feel. Consequently:

- **Rendition switching** (variant of the same song) = static burst, SAME
  frequency. **Channel switching** = new frequency, different sequence/story.
- Each channel will eventually have its own **radio-break content**: callsign
  spots, DJ breaks, narrative talk-shorts, parody commercials. These start
  hand-made and linked per song (preview/followup), and are generated later
  through writers_room. See [Radio breaks](#radio-breaks--model-and-build-phases).
- The multiplex app's dial **transition effect** is canonical. Port it more
  faithfully than v1's simplified static flicker (reference kept in
  `engines/prj/multiplex`).

## v2 — feedback capture (next build)

### Model

Per listener-act × playlist item, timecoded (user requirement):

```
objs type: Triptych::Feedback::Rating
  parent_id → playlist item
  data      → { rating: "up"|"down"|"fav", lane_id, audio_profile_id,
                at_seconds (timecode in track), heard_seconds, heard_pct,
                completed: bool, affect: ["moved"], created_at }
```

- **Explicit**: Reject / Keep / Beloved bakelite buttons (down/up/fav).
- **Affect tags**: emoji dropdown giving valence-neutral emotional coloring (a sad
  song can be a loved song). Contrived vocabulary, ONE dropdown of 8:
  😢 moved · 😌 serene · 🤘 charged · 😊 joyful · 🥹 nostalgic · 😤 defiant ·
  😶‍🌫️ drifting · 🫀 intense. Why one control: no honest second
  grouping survives scrutiny at this catalog size. Revisit if usage data
  shows clustering. Adjustable after real use.
- **Implicit** (influential, not determinative): completion = weak up,
  early-skip = weak down. Capture `heard_pct` and let weighting emerge from
  data. `FeedbackEvent::KINDS` already has the right vocabulary to borrow.
- **Rating objs are the only source of truth for feedback.** Backbeat's
  `Listener` representation is in-memory and process-local (see
  [backbeat](#backbeat)). It must never be the store.

### Endpoints

```
POST /trip/radio/feedback   { item_id, rating, at_seconds, heard_seconds, affect: [] }
GET  /trip/radio/feedback   → ratings map for current listener
```

## v3 — listening model

- Each full playthrough of a channel sequence is a **listen**. No two listens are
  identical (rendition variance, and later generated breaks).
- **Favorites**: every `fav` feeds an auto-generated per-listener lane,
  reorderable and playable like a normal playlist, with membership limited to favs.
- Listener identity: single-user now; multi-listener audience later.
  Capture data listener-agnostically but design queries as if a listener
  scope will appear.

## v4 — divination-driven generation

Catalog ceiling ~128 tracks: heuristics over ML, as decided. The adapted
pipeline: spread/hexagram draw → AxisMapper axes → resolver over
audio_profiles (energy/mood/key/era) → Recommend::Dealer slot roles for
sequencing → materialize as a new lane. Ratings overlay: favs lock, downs
drop, similarity fills gaps. The tarot player IS the generation interface,
not a separate tool.

---

## Namespace reintegration — writers_room / blish / backbeat / subtext

Ground truth from the code (2026-12-03). Each namespace gets a **role** in the
listener system and a **verdict**. The [boundary rules](#boundary-rules-anti-drift)
are binding for every build phase.

### Load topology (how they boot today)

- `lib/triptych/engine.rb` requires `subtext`, tells the Rails autoloader to
  ignore `lib/{subtext,backbeat,blish}`, requires `backbeat` in
  `after_initialize`, and registers Blish source `:triptych`.
- `lib/writers_room.rb` runs its own Zeitwerk loader (ignoring
  blish/subtext/backbeat/triptych/llm_kit/directable) and requires `subtext`
  and `blish`. `WritersRoom::Engine` registers Blish source `:writers_room`
  and calls `Subtext.boot!`.
- `Triptych::Narrative = ::WritersRoom` (alias, `lib/triptych/narrative.rb`).
  Writers_room UI is mounted inside the triptych engine at `/trip/narrative`.
- WR app-side code lives in the triptych engine `app/`:
  `app/{controllers,models,services,views,jobs,channels}/writers_room/`.
- `backbeat.rb` hand-requires a subset of subtext files in dependency order.
  **Do not reorder or Zeitwerk-ify these loaders.** They were tuned against
  autoloader conflicts (TAP-003, TAP-006).

### writers_room

**What it is:** narrative generation. A story spec becomes a project with characters and
scenes, and scenes are run as multi-agent LLM dialog with subtext psychology.

| area | files | state | listener-system role |
|---|---|---|---|
| Content pipeline | `app/services/writers_room/{content_generator,scene_director,streaming_scene_director,story_architect,spec_analyzer,transcript_exporter}.rb`, `lib/writers_room/editor.rb` | working; Project→Character→Scene AR models + migrations present; tests green | **Talk-shorts engine** (break phase B4). One WR `Project` per channel ("station"); hosts/callers = `Character`s; each talk-short = a `Scene`; `TranscriptExporter(:plain)` = script |
| Characters/psyche | `app/models/writers_room/{character,personality_card,character_profile,memory/*}.rb`, `app/services/writers_room/character_profile/*` | working | **DJ / host personas.** `PersonalityCard#voice_profile` + `speech_patterns` carry voice. A DJ is a WR `Character` even for single-voice breaks, so voice stays consistent across break kinds |
| Divination engines | `lib/writers_room/engines/divination/*` | data + clock complete; `TimewaveData` alias repaired (TAP-006) | **Players 3 & 4 backend.** Hexagram player = `IChingData`/`HexagramMapping`; astrology player = `CosmologicalClock#full_reading` |
| Tarot engines | `lib/writers_room/engines/tarot/*` | in use by `Triptych::Divination::Dealer` | **Already live** (tarot player). `StaticStorylines` (per-card premise × aligned/orthogonal/opposed) = seed premises for tarot-channel talk-shorts |
| Dramatica | `lib/writers_room/engines/dramatica/*` | engine + tests green; `/trip/narrative/drama/*` **routes have no controllers** (dead) | **Not in the listener path.** Optional later for storyform-structured talk-show arcs. Dead routes are a cleanup item |
| Triptych bridge | `lib/writers_room/engines/triptych/{audio_narrative_bridge,section_phase_mapper,variation_resolver,manifest_parser}.rb` | expects a stem-world manifest (sections + stem variations with gains) | **Reuse `SectionPhaseMapper` only** (section type → narrative phase, energy → tension). `AudioNarrativeBridge`/`VariationResolver` stay stem-world; LEAVE |
| Directable / LLMKit | `lib/writers_room/{directable,llm_kit}*` | superseded inside triptych by `Triptych::Prompts` (TAP-010) and `Triptych::LLM` (TAP-005) | **Do not use from new triptych code.** WR's own services keep using them |
| CLI / Config | `lib/writers_room/{cli,config}.rb` | standalone-gem leftovers | LEAVE |

**Verdict:** REVIVE as the break **authoring** layer, via a thin
`Triptych::Radio` adapter. Do not add radio concepts inside `WritersRoom::*`.

### subtext

**What it is:** the behavioral runtime: agents, profiles/dimensions, clocks +
`TickBus` (LocalBus pub/sub), behavior layers/stacks, interactions,
representations, and a `subtext_events` event store.

**Current consumers:** WR's `SubtextBehaviorEngine` (scene psychology, through
`app/services/writers_room/subtext/*`) and Backbeat (agent, dimensions,
`MusicalClock` via `ClockRegistry`).

**Verdict:** **DEPENDENCY ONLY. No direct integration.** Triptych radio code
never talks to `Subtext::*` directly. It benefits transitively when talk-shorts
run `SceneDirector` with a `SubtextBehaviorEngine`. If a phase seems to need
a new Subtext dimension, clock or layer, stop and amend this spec first.

### backbeat

**What it is:** the musical-time adapter over subtext. `MusicalClock` ticks on
section/beat boundaries. One `SessionBridge` per stem `Session` builds a subtext
agent with tempo/section/energy dimensions and three representations:
`Performance` (should splice/deepen/wild), `Listener` (engagement, splice
receptivity), and `Curator` (take/seam scoring).

**Coupling as found:** it is stem-world throughout. It reads `take.transient_map_path`,
`take.sections`, `seam.relation`, and `session.current_take`. It is called from
`BeaconsController` (section change) and `SplicesController` (splice).
`SessionBridge.for` caches bridges in a class-level hash (unbounded, lost on
restart). `Listener` state is in-memory only.

**Verdict:** **LEAVE for v2–v4 and B1–B3. Breaks sit between tracks, so they need
no intra-track clock.** Optional revival in B5 as a *signal source*: a
`Backbeat::ItemBridge` (lane item + audio_profile sections instead of
take/session) whose `EnergyDimension` trend tunes DJ tone. Its `Listener`
representation may be *hydrated from* Rating objs. It is never written as the
source of truth.

### blish

**What it is:** a publishing client that writes content into "Verse" books/leaves.
It has `Client` (book/leaf CRUD), `Publisher` (batch), `Importer`/`Listener`
(markdown manifests dropped in `ports/import/`), source registry + capabilities,
and a `blish_publications` polymorphic tracking table.

**State as found:**

- `blish_publications` table exists, and `Blish::Publication` works.
- **The host has no `Book` / `Leaf` / `Page` / `Section` / `Picture`
  models.** `Blish::Client` book/leaf ops and `Importer` raise NameError here.
  Only the file-drop half works: write `ports/import/<slug>/manifest.md` plus a
  `Publication` row. That is what `Triptych::BlishPublishable` (on `Cut`) does.
- Bug: `Triptych::Adapters::Publishing.client` calls `Blish::Client.new`
  without the required `source:`, so it always rescues to `nil`.

**Verdict:** **OPTIONAL / OFF the critical path.** Breaks do not depend on Blish.
In B5, approved break scripts may be published as one `transcript` book per
channel. That uses the `BlishPublishable` file-drop pattern (manifest + Publication row),
not `Blish::Client`, until a host Verse exists.

### Boundary rules (anti-drift)

1. **One new namespace: `Triptych::Radio`.** All break code lives there
   (`lib/triptych/radio/` + `app/{models,services}/triptych/radio/`). It *calls*
   writers_room. It never reopens `WritersRoom::*`, `Subtext::*`,
   `Backbeat::*` or `Blish::*` classes.
2. **Promoted primitives win.** New code uses `Triptych::LLM` (dev-free model
   default + visible model badge per the tracker design rule) and
   `Triptych::Prompts` (new `config/prompt_controls/radio_breaks.yml` pack).
   It does not use `LLMKit`/`WritersRoom::Directable`.
3. **writers_room is called through exactly two seams**, both in
   `Triptych::Radio::Writers`:
   - `persona_for(channel)` → WR `Character` (+ `PersonalityCard`)
   - `talk_short!(channel, premise)` → WR `Scene` run via `SceneDirector`
     → `TranscriptExporter(:plain)`
4. **Phase vocabulary is `WritersRoom::Scene::SCENE_PHASES`**
   (`opening rising_action midpoint climax falling_action resolution`).
   Divination's `PHASE_CONSTRAINTS` already uses it minus `falling_action`.
   No third vocabulary.
5. **No new tables.** Breaks are `objs` STI (zero-migration rule, consistent
   with the TAP schema ledger). WR's existing tables are used as-is.
6. **Human gate before air.** Generated breaks are `status: "draft"` until
   approved. Only `approved` breaks are scheduled.
7. **Stem-world classes stay stem-world.** `AudioNarrativeBridge`,
   `VariationResolver`, `Backbeat::SessionBridge`, `BlishPublishable` are not
   retargeted in place. Adapt by adding siblings, not editing.

---

## Radio breaks — model and build phases

### Break model

The v0.2 `lane.metadata.breaks = [{ position, kind, asset_path }]` is replaced.
Integer positions break on every drag-drop, and per-song breaks need to be shared
across the channels that carry the same song.

```
objs type: Triptych::Radio::Break
  name      → human label ("Whiskey Sour intro — Night Owl DJ")
  frmt      → kind: callsign | dj_intro | dj_outro | talk_short | commercial
  status    → draft | approved | retired
  parent_id → lane id (channel-scoped) | nil (shared across channels)
  content   → script text (plain)
  data      → { song_key,            # nil for callsign/commercial floaters
                placement: "before"|"after"|"floating",
                asset_path,          # audio under public/, nil until voiced
                duration_sec,
                source: "hand"|"generated",
                persona_id,          # WR Character id (generated)
                wr_scene_id,         # talk_short provenance
                model, prompt_preset # generation provenance (Triptych::LLM)
              }
```

- **`song_key`** identifies a *song*, not a rendition or item: the lyrics slug
  (`data/lyrics/<song_key>.md`) derived from the item's title with variant
  suffixes stripped. `Triptych::Radio::SongKey.for(item)` owns this derivation
  (see open decision OD-1).
- **Resolution order** for a slot (lane, song_key, placement): channel-scoped
  approved break → shared approved break → none. Floating breaks (callsigns,
  commercials) are placed by the schedule cadence.

### Channel arc

`Triptych::Radio::ChannelArc.for(lane)` gives each item position a phase:
`phase = SCENE_PHASES[(idx / n.to_f * 6).floor]`, with `SectionPhaseMapper`
energy as a tie-break hint. Generators use the arc so a DJ intro at `climax`
reads differently from one at `opening`, and talk-shorts land at
`midpoint`/`falling_action`.

### Broadcast schedule

`Triptych::Radio::Schedule.for(lane)` →
`[{ kind: :item|:break, id, stream_url, duration_sec }]`. The radio player
consumes this instead of the bare item list. Defaults (tunable in lane
`settings`): a callsign every 3 items and on channel tune-in, at most one break
between any two items, a talk-short at most once per listen. Channel switching
mid-break follows the same static/dial transition as mid-song.

### Build phases

| phase | scope | depends on | uses |
|---|---|---|---|
| **B0** cleanup | fix `Adapters::Publishing.client`; remove or stub dead `/narrative/drama` routes; document load topology in ARCHITECTURE | none (anytime) | n/a |
| **B1** hand breaks | `Radio::Break` obj, `SongKey`, `Schedule`; radio player plays breaks; minimal break list/upload UI | v2 shipped (shares radio player work) | nothing from WR |
| **B1.5** writers_room host integration | repair llm_kit constant collision, boot order, accounts question; verify tarot resurrection + persona creation; test-db hygiene (P-4) | B1 (parallel-ok) | `vendor/wr` reference, vendored `lib/writers_room` |
| **B2** scripted breaks | `ChannelArc`; `Radio::Writers.persona_for`; `radio_breaks.yml` prompt pack; generate `dj_intro`/`dj_outro`/`callsign`/`commercial` **scripts** (draft), approval UI | B1 | WR `Character`/`PersonalityCard`, `Triptych::Prompts`, `Triptych::LLM`, audio_profile + lyrics context |
| **B3** voicing | TTS adapter `Triptych::Adapters::Voice` → `asset_path`; persona voice mapping | B2; **TTS provider decision (OD-2)** | `PersonalityCard#voice_profile` |
| **B4** talk-shorts | `Radio::Writers.talk_short!`: station `Project` per channel, premise from `StaticStorylines` (tarot channels) or song themes; multi-voice voicing | B3, v4 (tarot channels exist) | WR `SceneDirector` (+ `SubtextBehaviorEngine`), `TranscriptExporter` |
| **B5** optional | Blish file-drop publish of approved scripts per channel; `Backbeat::ItemBridge` energy-trend tone hints | B2+ | Blish (`BlishPublishable` pattern), Backbeat |

**Context sent to break generators** (B2+): channel name/arc phase, the
previous and next song's title, `audio_profile` (energy, moods, genres, key,
bpm), cleaned lyrics excerpt, persona card, and recent breaks on this channel (to
avoid repeats). Lyrics context requires the cleaned catalog (see below).

---

## writers_room host integration — phase B1.5

*Added v0.4. The ".5" intermediate phase the operator asked for: work through
the WR-in-host repair before B2's persona features matter. This section is the
design; `vendor/wr` is the canonical reference implementation (a working
standalone). It does not have to conform — this engine is audio/music-first —
but it shows what correct boot looks like.*

### Diagnosis (confirmed 2026-12-04/05)

The rot is layered — peel in this order:

1. **llm_kit constant collision.** `lib/writers_room/llm_kit.rb` opens with
   `return if defined?(LLMKit)`. In the host, Bundler loads the `llm_kit` gem
   (path `LIBS/LLM_KIT`, v1.0.0) first — a **different, slimmer architecture**
   (`configurable.rb`/`resolver.rb`, 32-line main file) that lacks the vendored
   class-level DSL (`source_models_from`, `primary_llm`, `fallback_llm`,
   `default_llm`, modality models). The vendored copy (176 lines) is newer and
   what WR models actually call (`character.rb` lines 26–32). Result:
   `undefined method 'source_models_from' for WritersRoom::Character` at boot —
   the error seen live in dev.
2. **Fixed already (2026-12-04):** `writers_room_db` was configured in no
   environment → WR models now use the primary connection; the engine only
   appended `db/migrate_triptych` → now appends canonical `db/migrate` too;
   three latent dup-index migration bugs fixed; migrations run clean in dev
   for the first time. WR tables exist but are empty.
3. **accounts.** `writers_room_projects.account_id` is `null: false` with FK
   intent, but the host has **no accounts table at all** — multi-account
   machinery from the reference that may not apply here. VAMP is
   single-operator. Decision needed (below).
4. **Test-db hygiene (P-4).** dev `schema_migrations` has pre-existing gaps
   (audio_profiles versions missing despite the table being in heavy use), so
   `db:test:prepare` cannot build a clean test database. Host integration
   tests for B2 generation are written but unrunnable until repaired. This is
   host-context work — fan out to VAMP for it.

### Repair plan

**B1.5-a — llm_kit reconciliation (the core fix).** Namespace the vendored
copy as `WritersRoom::LLMKit` (it already lives at `lib/writers_room/llm_kit.rb`;
the file just declares a top-level module). Remove the early-return guard.
Because `character.rb` etc. sit inside `module WritersRoom`, Ruby's lexical
constant resolution then picks `WritersRoom::LLMKit` automatically — no gem
surgery, no cross-project effects, both architectures coexist. Verify:
`WritersRoom::Character.new` boots in the host; `source_models_from` resolves.
Alternative if namespacing reveals deeper coupling: port the four DSL calls in
the models to the gem's `Configurable` API instead — decide by whichever is
smaller; do not fork the gem.

**B1.5-b — accounts decision.** Options: (1) drop/nullable the account
references in this engine's migrations — single-operator host, WR is
persona infrastructure not a multi-tenant product; (2) model accounts as objs
and soft-link. Recommendation: **(1)** — the reference's account scaffolding is
the least relevant part for an audio/music deployment. Migrations have only
run in dev since 2026-12-04, so editing them now is still safe; once any real
data exists this window closes.

**B1.5-c — boot verification.** With a/b done: `Writers.persona_for(lane)`
creates a real project + character + personality card in dev; the B2
generation integration test passes (once P-4 unblocks); **the tarot player
renders** — it has been silently broken since forever and is the canary.

**B1.5-d — persona voice mapping.** `PersonalityCard.voice_profile` gains
`voice_id`/`tts_model` keys aligned with MODEL_GUIDANCE (clone house voices
once via `minimax/speech-2.8-hd`, reuse). Needed by B3, cheap to shape now.

**Out of scope for B1.5:** subtext behavior engine wiring, scene pipeline for
talk-shorts (B4), blish publishing (B5). The repair is judged by one standard:
*WR models load, persist, and serve personas in the host — nothing more.*

## Content layer — TPP-ESS

*Added v0.4. The fiction/content system extracted from the operator's Gemini
design conversation (source transcript:
`docs/content/Gemini-The Evolution of People People-20261205-0102.md`).*

- **`docs/content/STATION_BIBLE.md`** — canon: TPPLLC/GroundUP kayfabe, the
  three flagship stations (KMTM 96.9 Deadwood, WVDO 99.9 New Orleans, KROT
  106.9 Mount Shasta — matching the three album lanes), the 9-artist roster,
  shows/personalities, mythological subtext map, pinned concepts (The Quiet
  Between Us, The Left Hand Path hidden station).
- **`docs/content/VOICE_READY_SCRIPTS.md`** — verbatim hand-quality scripts:
  7 sponsor commercials, 3 Yogi Watson segments, 4 Local Focus examples
  (including the gold-standard Tamsin Holloway one), 3 philosophical station
  IDs. **These are ideal B1 hand-break seed content** — no generation needed,
  straight to voicing in B3.
- **`docs/content/GENERATOR_PROMPTS.md`** — the Local Focus and Quiet Between
  Us system prompts, verbatim, with `{{slot}}` variables already compatible
  with `Triptych::Prompts::PromptBuilder`. These become the `talk_short` and
  `dj_intro` templates of B2+/B4.
- **`docs/content/MODEL_GUIDANCE.md`** — OpenRouter script tiers and Replicate
  TTS tiers, **verified live against both APIs on 2026-12-05** (the transcript's
  model IDs were accurate). Includes the OD-2 amendment analysis.

### Content impact on existing phases

- **B1 gains free inventory:** the voice-ready scripts can be entered as hand
  breaks today (draft → approve), building the break library before any
  generation exists.
- **B2 persona identity:** DJ personas are not generic — "The Night Owl"
  default should give way to station-aligned personas (KMTM's dusty fatalism,
  WVDO's humid fatalism-with-brass, KROT's paranoid bunker energy). Personality
  cards should quote the station bible.
- **The Quiet Between Us is the subtext engine** — the operator's mechanism for
  encoding what songs are *about*. Its handwritten input blocks are per-song
  lore; storage decision deferred to B4 (obj data or lyrics-file front-matter,
  NOT a new table — SCHEMA_INVENTORY §9).
- **The Left Hand Path** — hidden fourth channel: unlisted, poltergeist
  behavior, exiled takes. Implementation sketch: a lane with `settings.hidden`
  + player-side dead-dial tuning trigger. Post-B4 at earliest.

## Data-quality prerequisite (non-blocking, required before v4 counts)

Noted by the operator: song/prompt matching in the profiler catalog has
parse/match errors, and lyric stage-directions leak into analysis (mis-gendered
tagging). A catalog re-run is owed. Test data is fine for v2/v3 and B1;
**the catalog must be re-analyzed before v4 generation or B2 lyric-context
breaks matter**, with cleaned lyrics and corrected prompt matching. (In
progress per HANDOFF: suno duration-fingerprint lyrics + LIMIT=100 re-run.)

## Open questions carried forward

- Cross-lane feedback pooling: resolve at v2 implementation. The recommendation
  leans yes, via a per-listener taste profile aggregating all listens.
- Implicit weighting: defer to data.
- Biofeedback: nothing to revive; revisit only after players 1–4 ship.

## Operator decisions (recorded 2026-12-03)

- **OD-1 song_key derivation — DECIDED.** Lyrics slug from title minus variant
  suffix (`Suckerpunch-2` → `suckerpunch`). Verify with a test over every
  current item at B1.
- **OD-2 TTS provider — DECIDED, amendment CONFIRMED 2026-12-05.** OpenRouter audio through the whole dev phase (free fish-audio/heygen tiers per the OpenRouter TTS collection); Replicate (`speech-2.8-hd` cloning, `inworld/realtime-tts-2`) as the production upgrade behind the same Voicer interface. Dev script default: `nvidia/nemotron-3-ultra-550b-a55b:free` (operator pick). Tie into the
  darkroom API later under the VAMP app context (where darkroom is available).
  Hand-voiced assets keep B1–B2 unblocked.
- **OD-3 DJ personas — DECIDED.** One DJ persona per channel; it reinforces
  each channel's identity.
- **OD-4 Dead drama routes — DECIDED.** Delete them in B0. Dramatica stays
  reachable via code and tests.
- **OD-5 Cross-lane feedback pooling — open**, resolve at v2 implementation
  (tracker LFB-107).
