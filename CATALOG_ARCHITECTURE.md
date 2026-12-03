---
type: architecture-doc
name: triptych-catalog-architecture
title: Catalog Architecture — sourcing, updates, and the two-database model
date: 2026-11-16
status: current
tags: [triptych, catalog, med, ingest, medsync, divination]
related: [HANDOFF.md, MED_TRACKER.md, SESSION_2026-11-16.md, WORK.md]
---

# Catalog Architecture

How Triptych's catalog is **sourced**, **updated**, and **consumed** — the two
sqlite databases, who writes to each, and where MED now sits
(frozen reference as of 2026-11-16; catalog rebuilt in VAMP per user decision).

---

## 1. The big picture

```mermaid
flowchart TB
    subgraph INTAKE["Intake — you curate this"]
        CATALOG["data/CATALOG/<br/>ALBUMS/&lt;album&gt;/&lt;song&gt;/master<br/>ALTS/&lt;song&gt;/alt<br/>STEMS/&lt;song&gt;/&lt;N Role&gt;.wav"]
        SUNO["data/suno-explorer-full-backup.json<br/>(3,233 clips · 348 liked)"]
    end

    subgraph ENGINE_DB["Engine data — engines/triptych-engine/ (sqlite + files, gitignored except beat_analyzer)"]
        ENTRIES["media/catalog.db → entries<br/>118 rows · UUID pk"]
        TMAPS["media/analysis/transient_maps/*.json"]
        SNAPS["media/suno_snapshots/*.json"]
        REFDB["media/med_catalog_reference.db<br/>2,576 frozen legacy entries<br/>(backfill source)"]
        SIDECAR2["beat_analyzer/*.py<br/>analyze_one · detect_sections · align_transients<br/>(extracted from vendor 2026-11-16)"]
    end

    subgraph AR_DB["VAMP primary DB — storage/db/primary/development.sqlite3"]
        WORKS["triptych_works"]
        TAKES["triptych_takes"]
        STEMS["triptych_stems"]
        SECTIONS["triptych_sections"]
        SEAMS["triptych_seams"]
        SEGMENTS["triptych_segments"]
        SESSIONS["triptych_sessions / cuts / spreads"]
    end

    subgraph MED["vendor/MED/ — FROZEN REFERENCE (severable)"]
        COLD["11 GB media tree + venv/cache leftovers<br/>→ cold storage / future re-link<br/>original catalog.db kept inside"]
    end

    CATALOG -- "ruby scripts/ingest_catalog.rb --reset<br/>CatalogIngest + Prober + SunoIndex" --> ENTRIES
    SUNO -- "title-match only<br/>(suno_id, match_confidence)" --> ENTRIES
    ENTRIES -- "scripts/analyze_catalog.rb<br/>shells out to analyze_one.py (librosa)" --> ENTRIES
    SIDECAR2 -.->|"python3 subprocess"| ENTRIES
    ENTRIES -- "bin/rails triptych:sync (MedSync)" --> WORKS
    ENTRIES --> TAKES
    ENTRIES --> STEMS
    ENTRIES --> TMAPS
    SIDECAR2 -.->|"detect_sections.py"| SECTIONS
    TAKES --> SECTIONS --> SEAMS
    TAKES --> SEGMENTS --> SESSIONS
    REFDB -.->|"selective ~10% backfill<br/>(decision pending)"| ENTRIES
    MED -.->|"frozen for reference"| REFDB
```

**Key rule:** the catalog DB is the *source of truth for what exists*; the AR
tables are the *working set for what plays*. `entries` answer "what audio do we
have and what is it like"; `triptych_*` rows answer "what can we do with it".

---

## 2. Catalog sourcing — `data/CATALOG/` → `entries`

`CatalogIngest` (`app/services/triptych/ingest/`) walks the curated tree.
Folder position **is** the metadata — no filename parsing:

```mermaid
flowchart LR
    subgraph TREE["data/CATALOG/"]
        A["ALBUMS/MEANTIME/Suckerpunch!/master.wav"]
        B["ALTS/Suckerpunch!/alt-take.wav"]
        C["STEMS/Suckerpunch!/1 Vocals.wav<br/>STEMS/Suckerpunch!/3 Drums.wav"]
    end

    A --> E1["entry · type=song<br/>metadata.song='Suckerpunch!'<br/>metadata.catalog_group='ALBUMS'<br/>metadata.release_master=true"]
    B --> E2["entry · type=song<br/>metadata.song='Suckerpunch!'<br/>lineage.variant_of→release"]
    C --> E3["entry · type=stem<br/>lineage.stem_type_group_name='Vocals'/'Drums'<br/>lineage.stem_from_id=parent suno_id"]

    E1 & E2 & E3 --> DB[("media/catalog.db<br/>entries")]
```

Per file, `Prober` adds `file_hash` (sha256), `file_size`, `duration_seconds`,
`format`, `sample_rate`, `bit_depth`. `SunoIndex` title-matches against the
export → `suno_id` + `match_confidence` (`exact`/`multi`/`fuzzy`).
Idempotent; `--reset` rebuilds in ~8 min.

**Stems' parent link** is `lineage.stem_from_id` = parent's **suno_id** when
matched, else parent entry UUID. This matters — see §6 gotcha.

---

## 3. Update paths — what writes where

```mermaid
flowchart TB
    subgraph WRITES["Write paths into media/catalog.db"]
        direction LR
        W1["ingest_catalog.rb --reset<br/><b>rebuilds all rows</b>"]
        W2["ingest_catalog.rb<br/><b>adds new files</b> (idempotent)"]
        W3["analyze_catalog.rb<br/><b>fills analysis fields</b><br/>bpm · bpm_source='librosa'<br/>time_signature · transient_map_path<br/><i>Vocals/Backing_Vocals/Drums stems + songs only</i>"]
        W4["suno snapshot endpoints<br/><b>media/suno_snapshots/</b>"]
    end

    DB[("entries<br/>available · dedup_status · lineage · metadata")]
    WRITES --> DB
    DB -- "MedSync upsert (triptych:sync)" --> AR[("triptych_* in VAMP primary db")]

    subgraph AR_WRITES["Write paths into AR db"]
        direction LR
        S1["MedSync → works/takes/stems/cohorts"]
        S2["SectionDetectJob → sections<br/>(segment_status: pending→ready)"]
        S3["Seam-scoring tasks → seams"]
        S4["Segmenter/jobs → segments"]
        S5["Sessions/cuts/spreads → app runtime"]
    end
    AR --> AR_WRITES
```

`MedSync` is **upsert-only and additive** — it never deletes AR rows, so
re-syncing after a catalog rebuild leaves prior-generation rows behind (§6).

---

## 4. Object model — the two schemas

```mermaid
erDiagram
    %% ── catalog.db (engine sqlite, UUID pks) ──
    entries {
        TEXT id PK "UUID"
        TEXT type "song|cover|remix|mashup|stem"
        TEXT file_path
        TEXT file_hash "sha256"
        REAL duration_seconds
        REAL bpm
        TEXT bpm_source "librosa|tag|NULL"
        TEXT time_signature
        TEXT suno_id "clip UUID"
        JSON lineage "variant_of · stem_from_id · stem_type_group_name"
        JSON metadata "song · catalog_group · release_master · dedup_status"
        TEXT transient_map_path
        INT available
        TEXT storage_tier
    }

    %% ── VAMP primary db (AR, integer pks) ──
    triptych_works {
        int id PK
        text slug UK
        text archetype_key UK "= metadata.song slug — variants group here"
        text title
        json tags
    }
    triptych_takes {
        int id PK
        int work_id FK
        int style_cohort_id FK
        text med_entry_id "= entries.id (the catalog link)"
        text suno_id
        text kind "song|cover|remix|mashup|cut"
        real bpm
        text bpm_source
        text master_path "= entries.file_path"
        text transient_map_path
        text segment_status "pending|ready"
        json capabilities "masters·split_track·multitrack"
    }
    triptych_stems {
        int id PK
        int take_id FK
        text role "lead_vocals|drums|bass|… (STEM_ROLE_MAP)"
        text bus "vocal|instrument"
        text file_path
    }
    triptych_sections {
        int id PK
        int take_id FK
        int position
        text kind "verse|chorus|…"
        real start_time
        real end_time
        real energy
        bool vocal_present
    }
    triptych_seams {
        int id PK
        int from_section_id FK
        int to_section_id FK
        text relation
        real score
        text grade
        real tempo_ratio
        int plays
    }
    triptych_segments {
        int id PK
        int take_id FK
        text recipe_digest UK
        text path "rendered wav"
        text state "rendering|ready|failed"
    }
    triptych_style_cohorts {
        int id PK
        text slug UK
        text name "A1|B4|… MED-era cohort dirs"
    }

    triptych_works ||--o{ triptych_takes : "archetype groups takes"
    triptych_takes ||--o{ triptych_stems : "multitrack parts"
    triptych_takes ||--o{ triptych_sections : "song structure"
    triptych_sections ||--o{ triptych_seams : "outgoing transitions"
    triptych_takes ||--o{ triptych_segments : "HLS chunks"
    triptych_style_cohorts ||--o{ triptych_takes : groups

    entries ||--o| triptych_takes : "med_entry_id (1:1, upserted)"
    entries ||..o{ triptych_stems : "via take (stem_from_id→parent suno_id)"
```

**Translation table** (catalog → AR):

| `entries` | → `triptych_*` | Rule |
|---|---|---|
| `metadata.song` | `works.archetype_key` | folder name → all variants (release + alts) share one Work |
| `type` (song/cover/remix/mashup) | `takes.kind` | FULL_MIX_TYPES only |
| `id` | `takes.med_entry_id` | upsert key |
| `file_path` | `takes.master_path` / `stems.file_path` | verbatim |
| stem + `stem_type_group_name` | `stems.role` | `STEM_ROLE_MAP` (Vocals→lead_vocals, Keyboard→keys, …); VOCAL_ROLES → bus=vocal |
| `stem_from_id` (suno_id) | `stems.take_id` | parent lookup: **live catalog entry first**, then suno_id, then med_entry_id |
| `[A-C]\d+` path part | `style_cohorts` | legacy cohort dirs only — CATALOG tree has none |
| librosa fields | `takes.bpm` etc. | straight copy |

---

## 5. Read paths — who queries which DB

```mermaid
flowchart LR
    subgraph CATALOG_READS["reads media/catalog.db directly"]
        RES["Divination::TracksetResolver<br/>gates: type + bpm_source='librosa'<br/>+ available + time_sig/tempo/<br/>require_vocal/energy filters"]
        SUN["Suno::Library + SunoController<br/>/trip/suno dashboard<br/>(liked × in-catalog × stemmed)"]
        ANA["analyze_catalog.rb<br/>(eligible = missing librosa fields)"]
    end

    subgraph AR_READS["reads AR db"]
        SEG["Render::Segmenter<br/>takes → segments"]
        SEC["Analysis::SectionDetector<br/>takes → sections"]
        PLAY["Playlist::Composer<br/>session.splice_log + segments → m3u8"]
        STREAM["streams_controller<br/>(HLS)"]
        DEAL["Divination::Dealer<br/>spread → pool_query → resolver"]
    end

    RES --> DEAL
    DEAL --> PLAY
    SEG --> PLAY --> STREAM
    SEC --> SEAMS_["seam graph → splice choices"]
```

**Notable:** `TracksetResolver` reads the **catalog DB**, not AR — so a take
only becomes resolvable when its catalog entry has `bpm_source='librosa'`
*and* `available=1`. That's the gate the analysis run cleared.

---

## 6. Two generations of data (why it looks confusing)

```mermaid
flowchart TB
    subgraph LEGACY_G["Legacy generation (frozen)"]
        LCAT["media/med_catalog_reference.db<br/>2,576 entries (frozen copy)"]
        LTAKES["1,579 takes + 240 stems<br/>med_entry_id → legacy UUIDs<br/>master_path → dead HQ/STUDIO/MED/…"]
    end
    subgraph CURRENT_G["Current generation (live)"]
        CCAT["media/catalog.db<br/>118 entries"]
        CTAKES["28 takes + 90 stems<br/>med_entry_id → new UUIDs<br/>master_path → engine data/CATALOG/"]
    end
    LCAT -->|"synced before 2026-11-16"| LTAKES
    CCAT -->|"synced 2026-11-16"| CTAKES
```

- **UUIDs don't collide** — `med_entry_id` overlap between generations: **0**.
- **`suno_id` DOES collide** — same clip matched in both catalogs → two takes
  share one suno_id. Fixed in `MedSync#find_parent_take`: resolve
  `stem_from_id` through the live catalog first so stems land on current-gen
  takes (previously 38 stems attached to dead-path legacy takes).
- **Old takes are inert** — the resolver only sees catalog rows, so legacy
  takes can't leak into playback. They exist only for reference/re-linking.
- **If MED returns to `HQ/STUDIO/MED/`** — legacy `master_path`s become valid
  again automatically.

---

## 7. Post-MED state (your decision of 2026-11-16)

Rebuilding the catalog entirely in VAMP; MED kept for reference pending cold-
storage reconnection. **Both runtime pieces were extracted into the engine
the same day — `vendor/MED` is no longer a runtime dependency:**

| Piece | Now at | Still needed for |
|---|---|---|
| `beat_analyzer/*.py` (+ `.rb` drivers) | `engines/triptych-engine/beat_analyzer/` | `analyze_catalog.rb`, `detect_sections.py` (1,538 pending segments), `align_transients.py` — system python3, no venv |
| frozen catalog | `media/med_catalog_reference.db` (14 MB, 2,576 entries) | ~10% backfill source — `legacy_med_db_path` |
| Media tree (~11 GB) | `vendor/MED/catalog/media` | Nothing in current catalog references it — **cleared for cold storage** |
| `venv/`/`cache/`/`__pycache__` | left in `vendor/MED/beat_analyzer/` | Dead — global librosa is used instead |
| `pull_media_from_cold.rb` / `relink_master_paths.rb` | `scripts/` (+ VAMP copies) | Cold-tier ops only — `MED_DB` → reference db; `DEST_ROOT` via `TRIPTYCH_PULL_DEST_ROOT` |

Everything else (ingest, analysis orchestration, sync, resolver, sections,
seams, segments, sessions, dashboard) is engine + VAMP code against the two
local databases above.
