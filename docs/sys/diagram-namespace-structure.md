---
type: report
name: diagram-namespace-structure
title: Diagram — Namespace Structure & Load Graph
description: Module tree, loader boundaries, and cross-namespace dependencies for the triptych-engine gem
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, diagram, namespaces, zeitwerk]
---

# Namespace Structure & Load Graph

← [ARCHITECTURE](../ARCHITECTURE.md)

## Module tree

```mermaid
graph TD
subgraph "Entry points lib/"
        T["lib/triptych.rb<br/>Zeitwerk loader, engine gate"]
        WR["lib/writers_room.rb<br/>Zeitwerk loader w/ ignores"]
        ST["lib/subtext.rb<br/>Zeitwerk loader + boot!"]
        BB["lib/backbeat.rb<br/>explicit requires"]
        BL["lib/blish.rb<br/>explicit requires"]
    end
subgraph "Triptych::Engine isolate_namespace"
        ENG["lib/triptych/engine.rb<br/>routes · initializers"]
        CFG["Triptych::Config<br/>env paths"]
        FH["Triptych::FfmpegHelper"]
        DIV["Triptych::Divination<br/>Dealer · AxisMapper · TracksetResolver"]
        SPL["Triptych::Splice<br/>TransitionStrategy"]
    end
subgraph "WritersRoom::Engine isolate_namespace"
        WENG["lib/writers_room/engine.rb"]
        LLM["LLMKit concern"]
        DIR["Directable<br/>controls/presets"]
        DEN["Engines::Dramatica<br/>Engines::Tarot<br/>Engines::Triptych<br/>Engines::Divination data"]
    end
subgraph "Subtext runtime"
        AG["Agent ← Guise::Actor"]
        PR["Profile + BaseDimension"]
        CK["Clocks<br/>System/Phase/Threshold/Composite + ClockRegistry"]
        TB["TickBus → LocalBus"]
        ES["Events::EventStore → subtext_events"]
        RP["Representable + Representations::*"]
        IN["Interactions::* lifecycle"]
        RT["Routing → Rez/Reg"]
    end
subgraph "Backbeat Subtext subclassing"
        MC["MusicalClock"]
        BD["Dimensions<br/>Tempo · Section · Energy"]
        BR["Representations<br/>Performance · Listener · Curator"]
        SB["SessionBridge"]
    end
subgraph "Blish"
        CLI["Blish::Client"]
        IMP["Importer · Listener"]
        MF["ManifestParser/Generator"]
        PUB["Publication model"]
    end

    T --> ENG --> CFG & FH & DIV & SPL
    WR --> WENG --> LLM & DIR & DEN
    ST --> AG & PR & CK & TB & ES & RP & IN & RT
    BB --> MC & BD & BR & SB
    BL --> CLI & IMP & MF & PUB
```

## Load & dependency edges

```mermaid
graph LR
    TRIPTYCH_RB["require 'triptych'"] -->|requires| WR_RB["writers_room.rb"]
    WR_RB -->|requires| BLISH_RB["blish.rb"] & SUBTEXT_RB["subtext.rb"]
    TRIPTYCH_RB -->|Rails defined| TRI_ENG[Triptych::Engine]
    WR_RB --> WRE[WritersRoom::Engine]

    TRI_ENG -->|initializer excludes lib paths| ZW["Zeitwerk ignore list<br/>engine.rb:13-18"]
    TRI_ENG -->|after_initialize| BB_REQ["require_relative '../backbeat'"]
    TRI_ENG -->|initializer| BLISH_REG["Blish.register_source(:triptych)"]
    WRE -->|initializer| BLISH_REG2["Blish.register_source(:writers_room)"]
    WRE -->|initializer| ST_BOOT["Subtext.boot! (guarded)"]

    BB_REQ --> SUBTEXT_RB
    DIVD["Divination::Dealer"] -->|default_spread_engine| TAROT["WritersRoom::Engines::Tarot::SpreadEngine"]
    CTRL["Beacons/Splices controllers"] --> BRIDGE["Backbeat::SessionBridge"] --> MC2["MusicalClock"]
```

## Who loads whom (reality vs. assumption)

| Edge | Mechanism | File |
|---|---|---|
| `triptych` → `writers_room` | `require "writers_room"` at top of entry | `lib/triptych.rb:3` |
| `writers_room` → subtext/backbeat/blish | gem-wide Zeitwerk loader ignores `lib/blish`, `lib/subtext`, `lib/backbeat`, `lib/triptych` | `lib/writers_room.rb:10-19` |
| Subtext boot | `Subtext.boot!` — idempotent; registers Rez handler, clocks, TickHandler, adapter, i18n | `lib/subtext.rb` (module_function) |
| Backbeat boot | Explicit `require_relative` list; `after_initialize` in engine | `lib/backbeat.rb`, `lib/triptych/engine.rb:52` |
| Blish boot | Explicit requires + `Configuration` singleton; `register_source` from each engine | `lib/blish.rb`, engine initializers |
| WritersRoom `Subtext.boot!` | WR engine initializer, rescued on failure | `lib/writers_room/engine.rb:31-39` |

## Cross-namespace call sites

| Caller | Callee | Location |
|---|---|---|
| `Triptych::Divination::Dealer#default_spread_engine` | `WritersRoom::Engines::Tarot::SpreadEngine.new` | `lib/triptych/divination/dealer.rb:136-138` |
| `SplicesController#create` | `Backbeat::SessionBridge.for(session).on_splice` | `app/controllers/triptych/splices_controller.rb` |
| `BeaconsController#create` | `bridge.on_section_change` + `PhaseBroadcaster` | `app/controllers/triptych/beacons_controller.rb` |
| `WritersRoom::SceneDirector#resolve_triptych_variation` | `WritersRoom::Engines::Triptych::VariationResolver` on `.prj/triptych-player/manifest.json` | `app/services/writers_room/scene_director.rb:183-195` |
| `Cut` publish | `Blish::Publication` via `Triptych::BlishPublishable` | `app/models/concerns/triptych/blish_publishable.rb` |
| `Scene` publish | `Blish::Client` via `WritersRoom::BlishPublishable` | `app/models/concerns/writers_room/blish_publishable.rb` |
| `Triptych::Session#wall` | `Musicwall::Wall` (host engine, optional) | `app/models/triptych/session.rb` |
| `WritersRoom` AR models | `belongs_to :account` (host model) | `project.rb`, `storyform.rb` |

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [request flow](diagram-request-flow.md)
