---
type: spec
name: listener-feedback-playlist-generation
description: Multi-player listening experiences, feedback capture, and feedback-driven playlist generation — inventory-first design leaning on existing triptych machinery
date: 2026-12-03
version: 0.2
status: active
supersedes: LISTENER_FEEDBACK_SPEC_v0.1_draft.md
---

# Listener Feedback & Playlist Generation — Spec v0.2

## Vision: a system of players

The wireless is not one player but a family of listening experiences, all
feeding the same feedback stream:

1. **Tombstone radio** (`/trip/radio` — shipped) — channel-surfing the lanes
2. **Tarot divination player** — the spread machinery ALREADY EXISTS
   (`lib/triptych/divination/`, spreads/readings controllers) and needs
   refurbishment, not reinvention
3. **Hexagram (i-ching) player** — the dealer already accepts a
   `hexagram_state` parameter; the casting UI does not exist yet
4. **Astrology/timewave player** — no existing machinery found; greenfield
5. **Dashboard canvas** — spec'd independently (different prototype port)
6. **Biofeedback** — end-of-spec luxury; nothing found in the namespace
   (no hrv/heart-rate/sensor code exists). Deferred unless a cheap input
   emerges.

## Existing machinery inventory — revive, refurbish, adapt

**Do not rebuild these. Adapt them.**

| machinery | state | verdict |
|---|---|---|
| `Divination::Dealer` / `AxisMapper` / `TracksetResolver` | complete pipeline: spread → musical axes → track pool query. Suits→domains, reversal inversions, phase constraints (opening/rising/climax/resolution), hexagram_state param | **REVIVE** — but `TracksetResolver` queries the old sqlite media db of stems/works. Adapt resolution to the multiplex catalog + audio_profiles. This is the core adaptation work. |
| `Recommend::Dealer` | 4-slot next-track roles (deepen/shift/change/wild) with phase weighting | **ADAPT** — slots are exactly what a generated playlist sequence needs; rewire candidates from seams/takes to full tracks |
| `FeedbackEvent` model | kinds: like boost bail hold skip mood_mismatch energy_high energy_low instrument_highlight — but FK'd to session/seam/take (stem world) | **REFURBISH** — the vocabulary is right (bail/skip = the weak negatives; mood_mismatch anticipates emoji tagging); needs a parallel or retargeted home for playlist-item feedback |
| `BeaconsController` | monotonic playhead telemetry + implicit feedback on section change | **ADAPT** — pattern is correct for radio listening telemetry; retarget at lanes/items |
| spreads/readings/song_readings UI + controllers | tarot spread drawing + reading views live at `/trip` | **REVIVE** — the divination player is mostly wiring these to playback |
| `Playlist::Composer` / `AlbumComposer` | m3u8/HLS segment composition for spliced stems | **LEAVE** — belongs to the stem world; full-track lanes don't need segment composition |
| writers_room (56 files), blish (8), backbeat (8), subtext (76) — all present as siblings of `lib/triptych/`, Zeitwerk-managed | writers_room = narrative/content generation framework (directable, editor, llm_kit, cli, engines); blish = publishing client for content engines (publisher/importer/manifest, vendored from workspace/blish); backbeat = musical-clock dimensions (energy/section/tempo) + representations (curator/listener/performance); subtext = largest namespace — agents, clocks, dimensions, engines, events | **REVIVE — this is the radio-break content infrastructure as assumed** (correction: an earlier pass of this spec wrongly declared these absent — survey tooling was defeated by the nested-repo layout). Needs a dedicated deep-read before the radio-break phase: what each generates, what state the engines are in, what `subtext`'s agent system was for. The dev-log `Importmap skipped missing path: writers_room/controllers/...` warnings indicate host-side JS pins exist for controllers that were never ported/removed — separate small cleanup |

## The channel model (corrected)

Lanes are not just playlists — they are **radio channels**: each carries the
SAME song-set sequenced differently, so each album-length sequence tells a
different story and has its own feel. Consequently:

- **Rendition switching** (variant of the same song) = static burst, SAME
  frequency. **Channel switching** = new frequency, different sequence/story.
- Each channel will eventually have its own **radio-break content**: callsign
  spots, DJ breaks, narrative talk-shorts, parody commercials — hand-generated
  per-song at first (preview/followup linkage), generated later via the writers_room/blish/subtext
  namespaces (verified present — see inventory). Late-phase; not spec'd
  here beyond reserving
  the lane-metadata shape: `metadata.breaks = [{ position, kind, asset_path }]`.
- The multiplex app's dial **transition effect** is canonical — port it more
  faithfully than v1's simplified static flicker (reference kept in
  `engines/prj/multiplex`).

## v2 — feedback capture (next build)

### Model

Per listener-act × playlist item, timecoded (user requirement):

```
objs type: Triptych::Feedback::Rating
  parent_id → playlist item
  metadata  → { rating: "up"|"down"|"fav", lane_id, audio_profile_id,
                at_seconds (timecode in track), heard_seconds, heard_pct,
                completed: bool, affect: ["moved"], created_at }
```

- **Explicit**: Reject / Keep / Beloved bakelite buttons (down/up/fav).
- **Affect tags**: emoji dropdown — valence-neutral emotional coloring (a sad
  song can be a loved song). Contrived vocabulary, ONE dropdown of 8:
  😢 moved · 😌 serene · 🤘 charged · 😊 joyful · 🥹 nostalgic · 😤 defiant ·
  😶‍🌫️ drifting · 🫀 intense. Rationale for one control: no honest second
  grouping survives scrutiny at this catalog size; revisit if usage data
  shows clustering. Adjustable after real use.
- **Implicit** (influential, not determinative): completion = weak up,
  early-skip = weak down — capture `heard_pct` and let weighting emerge from
  data. `FeedbackEvent::KINDS` already has the right vocabulary to borrow.

### Endpoints

```
POST /trip/radio/feedback   { item_id, rating, at_seconds, heard_seconds, affect: [] }
GET  /trip/radio/feedback   → ratings map for current listener
```

## v3 — listening model

- Each full playthrough of a channel sequence is a **listen**; no two listens
  identical (rendition variance, later: generated breaks).
- **Favorites**: every `fav` feeds an auto-generated per-listener lane —
  reorderable/playable like a normal playlist, membership limited to favs.
- Listener identity: single-user now; multi-listener audience later.
  Capture data listener-agnostically but design queries as if a listener
  scope will appear.

## v4 — divination-driven generation

Catalog ceiling ~128 tracks: heuristics over ML, as decided. The adapted
pipeline: spread/hexagram draw → AxisMapper axes → resolver over
audio_profiles (energy/mood/key/era) → Recommend::Dealer slot roles for
sequencing → materialize as a new lane. Ratings overlay: favs lock, downs
drop, similarity fills gaps. The tarot player IS the generation interface —
not a separate tool.

## Data-quality prerequisite (non-blocking, required before v4 counts)

Noted by the operator: song/prompt matching in the profiler catalog has
parse/match errors; lyric stage-directions leak into analysis (mis-gendered
tagging). A catalog re-run is owed. Test data is fine for v2/v3; **before v4
generation matters, the catalog must be re-analyzed** with cleaned lyrics
and corrected prompt matching.

## Open questions carried forward

- Cross-lane feedback pooling: resolve at v2 implementation — recommendation
  leans yes via per-listener taste profile aggregating all listens.
- Implicit weighting: defer to data.
- Biofeedback: nothing to revive; revisit only after players 1–4 ship.
