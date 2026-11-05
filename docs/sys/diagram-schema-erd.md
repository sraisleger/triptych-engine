---
type: report
name: diagram-schema-erd
title: Diagram — Schema ERD
description: Entity relationships across triptych_*, writers_room_*, blish_publications, and subtext_events tables
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, diagram, schema, erd, activerecord]
---

# Schema ERD

← [ARCHITECTURE](../ARCHITECTURE.md)

## Triptych tables (`db/migrate_triptych/`)

```mermaid
erDiagram
    triptych_works ||--o{ triptych_takes : has
    triptych_style_cohorts ||--o{ triptych_takes : groups
    triptych_takes ||--o{ triptych_stems : has
    triptych_takes ||--o{ triptych_sections : has
    triptych_takes ||--o{ triptych_arrangements : has
    triptych_takes ||--o{ triptych_segments : caches
    triptych_sections ||--o{ triptych_seams : "from_section"
    triptych_sections ||--o{ triptych_seams : "to_section"
    triptych_sessions ||--o{ triptych_cuts : records
    triptych_sessions ||--o{ triptych_feedback_events : collects
    triptych_cuts ||--o{ triptych_cut_events : orders
    triptych_cuts ||--o{ triptych_cuts : "forked_from"
    triptych_spreads ||--o{ triptych_spread_cards : deals
    triptych_albums ||--o{ triptych_album_tracks : sequences
    triptych_albums ||--o{ triptych_album_variants : "A/B/C"
    triptych_works ||--o{ triptych_album_tracks : work
    triptych_takes ||--o{ triptych_album_tracks : "base_take"
    triptych_style_cohorts ||--o{ triptych_album_variants : cohort
    triptych_song_readings }o--o| triptych_works : annotates

    triptych_sessions }o--o| triptych_takes : "current_take"
    triptych_sessions }o--o| triptych_spreads : spread
    triptych_sessions }o--o| triptych_albums : album
    triptych_sessions }o--o| triptych_album_variants : variant
```

### Key columns

| Table | Notable fields |
|---|---|
| `triptych_works` | `slug` (uniq), `title`, `archetype_key`, `tags` json |
| `triptych_takes` | `work_id` FK, `style_cohort_id`, `med_entry_id`, `suno_id`, `kind`, `bpm`, `bpm_source`, `key_signature`, `beats_per_bar`, `first_downbeat_offset`, `transient_map_path`, `tempo_groups`, `master_path`, `segment_status`, `capabilities` json |
| `triptych_sections` | `take_id`, `position` (uniq w/ take), `kind`, `start_time`, `end_time`, `energy`, `onset_density`, `vocal_present`, `confidence`, `detector_version`, `fingerprint` json |
| `triptych_seams` | `from_section_id`, `to_section_id`, `relation` (uniq triple idx), `offset_ms`, `correlation`, `tempo_ratio`, `key_distance`, `energy_delta`, `quantize`, `crossfade_ms`, `center_crossfade`, `bridge_strategy`, `bridge_path`, `score`, `grade`, `plays`, `held`, `bailed`, `rating`, `scorer_version` |
| `triptych_segments` | `take_id`, `recipe_digest` (uniq), `sequence`, `start_time`, `duration`, `path`, `byte_size`, `state`, `last_used_at` |
| `triptych_sessions` | `listener` poly, `spread_id`, `stream_mode`, `state`, `current_take_id`, `current_section_position`, `playhead`, `mixer_state`, `deal_snapshot`, `wall` ref (20260907), `album_id`, `album_variant_id`, `album_track_position`, `album_switch_log` |
| `triptych_cuts` | `session_id`, `forked_from_id`, `slug` (uniq), `duration_seconds`, `seam_count`, `render_state`, `render_path`, `waveform_path`, `promoted`, `edl` json |
| `triptych_cut_events` | `cut_id`, `position` (uniq w/ cut), `kind`, `seam_id`, `take_id`, `section_position`, `cut_time`, `source_in`, `source_out`, `payload` |
| `triptych_feedback_events` | `session_id`, `seam_id`, `take_id`, `section_position`, `kind`, `at_playhead`, `payload` |
| `triptych_spreads` | `listener` poly, `anchor_card_name`, `alignment`, `template_name`, `spread_data`, `axes`, `pool_query`, `phase_mapping`, `drawn_at`, `expires_at` |
| `triptych_albums` | `slug` (uniq), `title`, `state` |
| `triptych_album_tracks` | `album_id`, `work_id`, `base_take_id`, `position` (uniq w/ album) |
| `triptych_album_variants` | `album_id`, `style_cohort_id`, `key` (uniq w/ album, A/B/C), `name` |
| `triptych_listeners` | single-user placeholder listener |
| `triptych_song_readings` | `work_id` opt, `position`, hexagram + prose + card metadata |

### Enumerations (model-level, `app/models/triptych/`)

- `Take.kind` — song / cover / remix / mashup / stem-family values from MED.
- `Seam::RELATIONS` = `shift change deepen self`; `GRADES` = `excellent good usable risky`; `BRIDGE_STRATEGIES` = `crossfade tempo_bridge hard_cut transition_asset` (`seam.rb`).
- `Session.state` — `live`, `closed`; `stream_mode` — `masters`, stem modes.
- `Cut.render_state` — `pending` → `rendering` → `ready`/`failed`.
- `CutEvent.kind` — `segment`, `seam`, `arrangement`, `mode`, `feedback`.
- `FeedbackEvent.kind` — like, boost, bail, hold, skip, mood/energy mismatch, instrument highlight.
- `Segment.state` — `ready`, `rendering`, `failed`.
- `Album.state` — `live`, `archived`.

## WritersRoom + shared tables (`db/migrate/`)

```mermaid
erDiagram
    account ||--o{ writers_room_storyforms : owns
    account ||--o{ writers_room_projects : owns
    writers_room_storyforms ||--o{ writers_room_projects : "optional"
    writers_room_projects ||--o{ writers_room_characters : casts
    writers_room_projects ||--o{ writers_room_scenes : contains
    writers_room_projects ||--o{ writers_room_story_specs : specs
    writers_room_projects ||--o{ writers_room_subtext_states : persists
    writers_room_characters ||--|| writers_room_character_profiles : has
    writers_room_character_profiles ||--o{ writers_room_memories : "STI base"
    writers_room_character_profiles ||--o| writers_room_personality_cards : uses
    writers_room_characters ||--|| writers_room_subtext_states : snapshot
    writers_room_scenes ||--o{ writers_room_scene_reviews : reviewed

    writers_room_memories ||--o{ writers_room_memories : "parent_memory"
```

| Table | Notes |
|---|---|
| `writers_room_storyforms` | `structure`, `dynamics` json; status draft/complete/archived |
| `writers_room_projects` | `settings` json (`subtext_enabled`, `content_rating`) |
| `writers_room_characters` | `archetype` (Dramatica 8), `directable_controls` json, `llm_config` |
| `writers_room_scenes` | `character_ids` json array, `status` enum, `transcript`, `settings.current_phase`, `cost`, `llm_calls` |
| `writers_room_character_profiles` | `subtext`, `constitution`, `psychological_state`, `core_traits`, `activity_feed`, `evolution_history`, `arc_milestones` (all json) |
| `writers_room_memories` | **STI** — `FormationMemory`, `RecallMemory`, `EventMemory`, `MetaMemory`, `CommonMemory`, `SecondaryMemory`, `PresetMemory`; clarity/reinforcement/emotional_intensity validations; acts-as-taggable-on `tags/topics/narrative_contexts` |
| `writers_room_subtext_states` | `subtext_agent_id` (uniq), `dimension_state`, `effective_state`, `event_stream_cursor` |
| `writers_room_story_specs` | `parsed_sections`, `open_questions`, `answered_questions`, `conversation_history`, `generated_entities` (all json); status analyzing/chatting/generating/completed |
| `blish_publications` | `publishable` poly, `source_identifier`, `namespace`, `metadata` (title/slug/url accessors), `published_at` |
| `subtext_events` | `aggregate_type`, `aggregate_id`, `event_type`, `payload`, `clock_source`, `sequence` — the Subtext EventStore backing |

Migrations of note: `20260829000001_create_triptych_catalog.rb` (10 tables), `20260828000001_create_triptych_spreads.rb`, `20261012000001_create_triptych_albums.rb` (also adds album refs to sessions), `20260831080001/2` (listeners + splice_log), `20260907000001` (wall ref), `20261102000001` (song readings).

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [behavioral runtime](diagram-behavioral-runtime.md)
