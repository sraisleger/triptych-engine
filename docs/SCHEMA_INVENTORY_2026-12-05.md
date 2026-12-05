---
type: report
name: schema-inventory-2026-12-05
description: Mermaid codemaps of the VAMP/triptych schema clusters, overlap and deficiency findings, and Obj/Conx/Loc-first guidance for the listener-feedback build
date: 2026-12-05
version: schema.rb @ 2026-12-04 (post writers_room repair)
status: reference
---

# Schema Inventory — VAMP × Triptych

Source of truth: `VAMP/db/schema.rb` (re-dumped 2026-12-04 after the writers_room repair — now accurate) plus engine migration directories. 77 tables in primary; satellite databases (darkroom, waveform, sonicarchitect, lyricstudio) are engine-local and out of scope here.

**Note:** the codemaps mentioned as created in the parallel session were not found on disk — these diagrams are generated fresh from `schema.rb`, which is authoritative.

## Contents
1. [The two object worlds](#1-the-two-object-worlds)
2. [General schema (Blackbox core)](#2-general-schema-blackbox-core)
3. [Multiplex catalog / profiler](#3-multiplex-catalog--profiler)
4. [Splice-world triptych tables](#4-splice-world-triptych-tables)
5. [Radio/arranger world (objs STI)](#5-radioarranger-world-objs-sti)
6. [writers_room / subtext / blish](#6-writers_room--subtext--blish)
7. [Overlap findings](#7-overlap-findings)
8. [Deficiency findings](#8-deficiency-findings)
9. [Obj/Conx/Loc-first guidance](#9-objconxloc-first-guidance)

---

## 1. The two object worlds

The single most important structural fact: **VAMP has two parallel object systems with different id types**, and the radio/arranger build lives entirely in the UUID one while legacy playback lives in the serial one.

| | UUID world | Serial world |
|---|---|---|
| id type | `id: :string` (UUID) | auto-increment integer |
| tables | objs, conxs, locs, events, msgs, ledgers | everything else |
| soft delete | `deleted_at` everywhere | rare |
| extensibility | STI `type` + `data`/`settings` json | fixed columns |
| used by | playlist arranger, radio, ratings, breaks | splice playback, profiler, swoon, studio |

Nothing may join across the boundary by foreign key — every cross-world reference is a soft id stored in json (e.g. `Item.audio_profile_id` integer inside obj `data`).

## 2. General schema (Blackbox core)

```mermaid
erDiagram
    objs {
        string id PK "UUID"
        string type "STI"
        string name
        string frmt "format/kind slot"
        string status
        string parent_id FK "soft → objs"
        string owner_id "soft → actor"
        string group_id "soft grouping"
        string loc_id FK "soft → locs"
        string alt_id "external system id"
        integer seq "ordering"
        text content
        json data
        json settings
        datetime deleted_at
    }
    conxs {
        string id PK "UUID"
        string type "STI"
        string src_id FK "soft → objs"
        string dst_id FK "soft → objs"
        string parent_id
        integer seq
        json data
        datetime deleted_at
    }
    locs {
        string id PK "UUID"
        string type "STI"
        string name
        decimal lat
        decimal lng
        string address
        string uri
        string parent_id
        json data
    }
    events {
        string id PK "UUID"
        string type "STI"
        string actor_id "soft"
        string record_id "soft polymorphic"
        string record_type
        string action
        datetime occurred_at
        json payload
    }
    msgs {
        string id PK "UUID"
        string conx_id FK "soft → conxs"
        string topic
        text body
        datetime sent_at
        datetime opened_at
        json data
    }
    ledgers {
        string id PK "UUID"
        string actor_id
        string item_id
        decimal amount
        integer qty
        string uom
    }
    objs ||--o{ objs : "parent_id (tree)"
    objs ||--o{ conxs : "src/dst edges"
    locs ||--o{ objs : "located objects"
    conxs ||--o{ msgs : "messages on edges"
```

**This is the schema the operator directive points at.** Already in use by the radio build: lanes, items, ratings, listens, breaks, favorites are all `objs` rows with STI types.

## 3. Multiplex catalog / profiler

```mermaid
erDiagram
    audio_profiles {
        integer id PK
        string file_path
        string lyrics_path
        integer profileable_id "soft polymorphic"
        string profileable_type
        json acoustic_data
        json curves_data
        json context_meta
        json llm_usage
        binary embedding
        string embedding_model
    }
    listener_profiler_listener_profiles {
        integer id PK
        json anchor_artists
        json genre_fingerprint
        json mood_archetypes
        json aesthetic_vocab
        json scores
        json temporal_signature
        text archetype_desc
    }
    listener_profiler_imported_data {
        integer id PK
    }
    objs }o--|| audio_profiles : "Item.data.audio_profile_id (soft)"
```

`audio_profiles` is the anchor of the multiplex world: one row per analyzed audio file, polymorphically attachable. Playlist items reference it by soft integer id inside obj json.

## 4. Splice-world triptych tables

```mermaid
erDiagram
    triptych_works {
        integer id PK
        string slug
        string archetype_key
        json tags
    }
    triptych_albums {
        integer id PK
        string slug
        string state
    }
    triptych_album_tracks {
        integer id PK
        integer album_id FK
        integer work_id FK
        integer base_take_id
        integer position
    }
    triptych_album_variants {
        integer id PK
        integer album_id FK
        integer style_cohort_id FK
        string key
    }
    triptych_takes {
        integer id PK
        float bpm
        string key_signature
        string kind
        json capabilities
        string master_path
    }
    triptych_stems {
        integer id PK
        integer take_id FK
        string role
        string bus
        json active_regions
    }
    triptych_sections {
        integer id PK
        integer take_id FK
        float start_time
        float end_time
        float energy
        json fingerprint
    }
    triptych_seams {
        integer id PK
        integer from_section_id FK
        float correlation
        string grade
    }
    triptych_sessions {
        integer id PK
        integer listener_id FK
        integer current_take_id
        json deal_snapshot
    }
    triptych_cuts {
        integer id PK
        integer session_id FK
        json edl
        string render_path
    }
    triptych_feedback_events {
        integer id PK
        integer session_id FK
        integer take_id FK
        integer seam_id FK
        string kind
        float at_playhead
        json payload
    }
    triptych_listeners {
        integer id PK
        string name
        string role
        json preferences
    }
    triptych_albums ||--o{ triptych_album_tracks : has
    triptych_works ||--o{ triptych_album_tracks : is
    triptych_takes ||--o{ triptych_stems : has
    triptych_takes ||--o{ triptych_sections : has
    triptych_sections ||--o{ triptych_seams : joins
    triptych_sessions ||--o{ triptych_cuts : renders
    triptych_sessions ||--o{ triptych_feedback_events : "legacy feedback"
```

Plus tarot/reading tables (`triptych_spreads`, `triptych_spread_cards`, `triptych_song_readings` — hexagram fields present), `triptych_arrangements`, `triptych_segments` (render cache), `triptych_style_cohorts`, `triptych_cut_events`.

**Key fact for the spec:** this is the stem/splice playback world the spec calls "old" — `TracksetResolver` still points here. `triptych_feedback_events` is the legacy feedback system (session/take/seam-keyed, per-playhead) — see overlap findings.

## 5. Radio/arranger world (objs STI)

```mermaid
erDiagram
    objs_lane "objs type=Playlists::Lane" {
        json data "color, notes, settings dj_name"
    }
    objs_item "objs type=Playlists::Item" {
        json data "file_path, audio_profile_id, snapshot"
    }
    objs_rating "objs type=Feedback::Rating" {
        json data "rating, affect, heard_pct, lane/profile ids"
    }
    objs_listen "objs type=Feedback::Listen" {
        json data "lane_id, item completion"
    }
    objs_break "objs type=Radio::Break" {
        json data "song_key, placement, asset_path, source, persona_id, model"
    }
    objs_lane ||--o{ objs_item : "parent_id"
    objs_item ||--o{ objs_rating : "parent_id"
    objs_lane ||--o{ objs_break : "parent_id nullable = shared"
```

Everything the listener-feedback spec has built lives here and **no new tables were needed** — the pattern the operator wants continued.

## 6. writers_room / subtext / blish

```mermaid
erDiagram
    writers_room_projects {
        integer id PK
        integer account_id FK "→ host accounts"
        json settings
    }
    writers_room_characters {
        integer id PK
        integer project_id FK
        string archetype
        json personality
        json directable_controls
        json llm_config
        text system_prompt
    }
    writers_room_character_profiles {
        integer id PK
        integer character_id FK
        integer personality_card_id FK
        string arc_type
        float arc_progress
        json core_traits
    }
    writers_room_personality_cards {
        integer id PK
        integer account_id FK
        json voice_profile
        json speech_patterns
        json example_dialog
    }
    writers_room_scenes {
        integer id PK
        integer project_id FK
        json character_ids
        text setup
        boolean generated
        float cost
    }
    writers_room_storyforms {
        integer id PK
        integer account_id FK
    }
    writers_room_story_specs {
        integer id PK
        integer project_id FK
    }
    writers_room_projects ||--o{ writers_room_characters : has
    writers_room_characters ||--|| writers_room_character_profiles : has
    writers_room_character_profiles ||--o| writers_room_personality_cards : voices
    writers_room_projects ||--o{ writers_room_scenes : contains
```

Plus `writers_room_memories`, `writers_room_subtext_states`, `writers_room_scene_reviews`, `subtext_events`, `blish_publications`. These tables were **created for the first time on 2026-12-04** — they are empty in dev.

## 7. Overlap findings

1. **Triple event-sourcing tables:** `subtext_events`, `wired_events`, and `dopler_events` are structurally identical (`aggregate_id/type`, `event_type`, `payload`, `sequence`, `clock_source`). Three frameworks each created their own copy. Not harmful, but if a fourth event-sourced system appears, reuse one.
2. **Two feedback systems:** `triptych_feedback_events` (serial, splice-world: session/take/seam/playhead) vs. the new `objs` Ratings/Listens (UUID, catalog-world). This is *intentional* per the spec — the splice system is seam-level engineering feedback, the new one is listener preference — but nothing should write to both. Recommendation: legacy table is read-only history.
3. **Two listener identities:** `triptych_listeners` (serial, splice-world) vs. the spec's planned listener scope on objs. Single-user for now, but eventually one must win. Recommendation: when multi-listener arrives, model listeners as `objs` and store only soft ids; do not extend the serial table.
4. **ActiveStorage exists but unused by radio:** break audio uploads write to `public/audio/breaks/` directly. Acceptable for dev; if assets ever need lifecycle management, `active_storage_blobs` is already migrated.
5. **`inferences` table (blackbox) already logs LLM cost/model/latency** polymorphically — when BreakWriter generation needs cost tracking, pointing an inference row at the break obj (`inferable`) beats adding columns to objs.
6. **Engine `db/migrate` vs `db/migrate_triptych` duplication** — `20260627000006_create_blish_publications` exists in both. Now that the canonical chain is appended to the host, the `migrate_triptych` copy is redundant (identical content, same version — harmless but confusing).

## 8. Deficiency findings

1. **No host `accounts` table in schema.rb at all** — yet `writers_room_projects.account_id` is `null: false` with FK intent. WR creation paths must pass `account: nil`-tolerant data or the FK-less column simply holds nil/whatever. In practice `Writers.persona_for` creates projects without accounts; if accounts never materialize, the column is dead weight. **Spec decision needed.**
2. **No table for generated-script storage distinct from scenes.** `writers_room_scenes` has `generated`/`cost` but the scene→script text output channel is unclear — talk-short output storage should be confirmed during the .5 integration (may be fine — `content`/json columns exist).
3. **`triptych_sessions.listener_id` → serial `triptych_listeners`** — the only cross-reference from splice world to listener identity, reinforcing that the serial listener table is legacy.
4. **Nothing links objs-world to catalog works.** `triptych_works`/`triptych_album_tracks` (the album canon) and playlist `Item`s (the radio reality) have no shared key — items only know `audio_profile_id` + `file_path`. The `song_key` derivation (lyrics slug) is currently the *de facto* bridge; consider it the canonical join until v4 resolves the multiplex mapping.
5. **`conxs` entirely unused** — zero rows expected anywhere. Every relational fact so far (lane→item, item→rating, break→lane) is expressed via `parent_id` trees, which means any object can only have ONE structural parent. See guidance below.
6. **`locs` unused** — the station fiction (Deadwood/New Orleans/Mount Shasta) is a natural fit.

## 9. Obj/Conx/Loc-first guidance

Per operator directive: prefer the general schema over new migrations. Mapping the remaining spec needs:

| Spec need | Table? | Recommendation |
|---|---|---|
| Ratings, listens, breaks | — | done: objs STI ✓ |
| DJ persona link (lane ↔ WR character) | none | lane `data.settings.dj_character_id` soft id (already the pattern) |
| TPP-ESS artist roster (9 artists) | none | `objs` type `Radio::Artist` — name/lore/sonic palette in `data`; `conxs` edges artist→lane(station) |
| Station identity/fiction | none | `locs` rows for Deadwood/NOLA/Shasta + lane `loc_id` — free geography for fiction |
| Sponsor/commercial copy | none | `objs` type `Radio::Sponsor` — copy in `content`, voice direction in `data` |
| TPPLLC chatroom/kayfabe | none | `msgs` on `conxs` between character-ish objs — the schema was *built* for this |
| Break generation cost tracking | none | `inferences` rows, `inferable` → break obj |
| Listener identity (future) | none | `objs` type `Feedback::Listener` — NOT the serial legacy table |
| Talk-short scripts (B4) | confirm | writers_room scene content if usable; else obj `content` — do not add a table |

**Rule of thumb going forward:** `parent_id` for ownership trees (one parent), `conxs` for everything relational (many-to-many, typed, sequenced), `events` only for append-only logs, `msgs` for anything conversational, `locs` for anything with place.

---

*Generated from `VAMP/db/schema.rb` as re-dumped 2026-12-04. If schema.rb drifts again (it was stale for months before the WR repair), regenerate rather than trust.*
