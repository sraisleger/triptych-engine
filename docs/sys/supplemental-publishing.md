---
type: report
name: supplemental-publishing
title: Supplemental — Blish Publishing Pipeline
description: Blish sources, capabilities, port-based import, manifest format, client API, and Publication records
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, supplemental, blish, publishing, import]
---

# Supplemental — Blish Publishing Pipeline

← [ARCHITECTURE](../ARCHITECTURE.md)

## Model

Blish is a **capability-scoped publishing client + port-based import loop** that turns filesystem "packages" (manifest + content files) into `Book`/`Leaf` content on the host app and records `Blish::Publication` rows here.

```mermaid
graph LR
subgraph "Producers"
        TRI["Triptych::Engine<br/>source :triptych"]
        WRE["WritersRoom::Engine<br/>source :writers_room"]
    end
subgraph "Blish"
        SRC["Source<br/>type · capabilities · default_namespace · token"]
        CLI["Blish::Client"]
        LST["Listener<br/>scan ports/import<br/>auto_manifest"]
        MP["ManifestParser<br/>md/yml/json + front-matter + mermaid"]
        MG["ManifestGenerator"]
        IMP["Importer"]
        PUB["Blish::Publication<br/>poly publishable"]
    end
subgraph "Host Verse"
        BOOK["Book / Leaf<br/>Page / Section / Picture"]
        IDX["leaf_search_index"]
    end

    TRI & WRE -->|register_source| SRC --> CLI
    LST --> MG --> MP --> IMP --> BOOK
    CLI --> BOOK & IDX
    CLI --> PUB
    IMP -->|success| ARCH[ports/archive]
    IMP -->|failure| STASH[ports/stash]
```

## Sources & capabilities

`Source.new(producer, type:, capabilities:, default_namespace:, token_required:)` registers under `Blish.register_source` (called by `Triptych::Engine` and `WritersRoom::Engine` initializers). `Source#can?(capability)` — `admin` grants all; others checked against registered `:read/:write/:import/:publish/...`. `Client#initialize(source:)` enforces them per-operation.

## Port layout

Under `Rails.root.join("ports")` (created by `Blish::Listener`/`Client` as needed):

| Dir | Role |
|---|---|
| `import/` | packages ready to ingest (dir per publication) |
| `auto_manifest/` | directories scanned to synthesize a manifest before import |
| `archive/` | successfully imported packages |
| `stash/` | failed imports (error kept for retry) |
| `export/` | outbound packages |

## Client API (`lib/blish/client.rb`)

`Blish::Client.for(source_name)` / `.new(source:)`:

- **Books** — `find_or_create_book`, `update_book`, `book`, `books`.
- **Leaves** — `find_or_create_leaf` (publication-namespace scoped), `update_leaf`, `create_section`, `create_page`, `create_picture`.
- **Content** — `create_content` / `update_content` dispatch by leaf type.
- **Tracking** — `record_publication(publishable:, ...)` → `Blish::Publication` rows keyed by `source_identifier` + `namespace`.
- **Search** — `search` via `leaf_search_index`.
- **Events** — `Blish.on(event)`/`emit(:book_published, ...)` through `Configuration#events`.

> `Book`, `Leaf`, `Page`, `Section`, `Picture`, `leaf_search_index` are **host-app (Verse) models** — not in this gem's `app/models`. Blish code calls them directly; this is the one hard host dependency besides `Account`/`Musicwall`.

## Import flow

1. `Listener#scan_imports` iterates `ports/import/*`.
2. Optional `ManifestGenerator.generate(dir)` from `auto_manifest` — writes `manifest.md` (YAML front matter + file tree outline).
3. `ManifestParser.parse(path_or_io)` — YAML front matter + markdown/YAML/JSON body → `Node` tree (sections → pages → pictures); `mermaid` block extracted.
4. `Importer#import(manifest_path)` — `Client#find_or_create_book`, `process_tree` (sections→pages→pictures), `record_publication`, then `archive!` or `stash!` + error log.

## WritersRoom & Triptych concerns

- `WritersRoom::BlishPublishable` — `publish_to_blish` → `Client.for(:writers_room)` → `record_publication` + `update_column(:generated, true)` where present; logs failures.
- `Triptych::BlishPublishable` — `publish_to_blish` → writes `edl.md` (from `Cut#edl`) + `manifest.md` into `ports/import/triptych-cut-<id>/`, then `Blish::Publication.create!(source_identifier: "triptych-cut-#{id}", publishable: self)` — the actual import completes on the Listener's next scan.

`Blish::Publisher` offers `batch_publish`/`validate` conveniences over clients.

## Key files

| Component | File |
|---|---|
| Client | `lib/blish/client.rb` |
| Config & registry | `lib/blish/configuration.rb` |
| Source | `lib/blish/source.rb` |
| Listener | `lib/blish/listener.rb` |
| Importer | `lib/blish/importer.rb` |
| Manifest gen/parse | `lib/blish/{manifest_generator,manifest_parser}.rb` |
| Publisher | `lib/blish/publisher.rb` |
| Publication model | `app/models/blish/publication.rb` |
| Concerns | `app/models/concerns/{triptych,writers_room}/blish_publishable.rb` |
| Migration | `db/migrate/20260627000006_create_blish_publications.rb` |

← [ARCHITECTURE](../ARCHITECTURE.md)
