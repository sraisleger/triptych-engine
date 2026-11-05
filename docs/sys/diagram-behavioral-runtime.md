---
type: report
name: diagram-behavioral-runtime
title: Diagram — Subtext & Backbeat Behavioral Runtime
description: Workspace/agent/profile/dimension model, clock + TickBus pipeline, event store, representations, and the Triptych session bridge
date: 2026-11-04
version: triptych 0.1.0
tags: [architecture, diagram, subtext, backbeat, event-sourcing, ticks]
---

# Subtext & Backbeat Behavioral Runtime

← [ARCHITECTURE](../ARCHITECTURE.md)

## Core model

```mermaid
graph TD
    WS["Subtext::Workspace<br/>agent registry · interactions<br/>resource_pools · clock"]
    AG["Subtext::Agent<br/>extends Guise::Actor<br/>id · effective_state · Representable"]
    PR["Subtext::Profile<br/>named dimensions"]
    DIM["BaseDimension subclasses<br/>current_state · subscribe_to_tick<br/>handle_interaction_phase"]
    ES["Events::EventStore<br/>subtext_events table"]
    REP["Representations::Engine<br/>proxy/observer/group contexts"]

    WS -->|register_agent| AG
    AG --> PR --> DIM
    AG --> REP
    WS -.append.- ES
    AG -.rebuild_from_events.- ES
    DIM -.emit_state_change!-.-> LocalBus[(LocalBus)]
```

## Tick pipeline

```mermaid
sequenceDiagram
    participant CK as Clocks
    participant TB as TickBus
    participant TH as TickHandler
    participant CE as CollectiveEnvironment
    participant CBE as ContextualBehaviorEngine
    participant DM as Dimensions
    participant ES as EventStore

    CK->>TB: publish_tick with clock_source, scale, at, ctx
    TB->>TH: handle ctx
    TH->>CE: calculate clock_source
    CE->>CE: group agents by expression_locale region
    CE->>CE: average numeric effective_state keys
    CE->>CK: apply_collective_influence region + vector
    TH->>CBE: route_all!
    TH->>ES: append tick_completed event
    TB->>DM: subscribe_scale musical filtered msgs
    DM->>DM: update dimension state, emit_state_change!
```

## Backbeat specialization

```mermaid
graph LR
subgraph "Triptych playback"
        BC[BeaconsController] -->|on_section_change| SB
        SP[SplicesController] -->|on_splice| SB
    end
subgraph "Backbeat::SessionBridge - per session"
        SB["SessionBridge.for(session)<br/>cached @bridges"]
        WSW["Subtext::Workspace<br/>:triptych_session_N"]
        AGL["Subtext::Agent<br/>listener_N"]
    end
subgraph "Agent profile"
        TD["TempoDimension<br/>bpm, target, stability"]
        SD["SectionDimension<br/>position, kind, count, visited"]
        ED["EnergyDimension<br/>energy, peak, avg, trend"]
    end
subgraph "MusicalClock - scale :musical"
        MC["tick_section! → beat/bar/section ctx<br/>tick_beat! → fine-grained ctx"]
    end
subgraph "Representations - Rep operator"
        PERF["Performance<br/>should_splice/deepen/wild?"]
        LST["Listener<br/>engagement · splice receptivity"]
        CUR["Curator<br/>recommend_take · evaluate_seam · should_finalise?"]
    end

    SB --> WSW --> AGL
    AGL --> TD & SD & ED
    SB --> MC
    TD & SD & ED -->|TickBus musical| MC
    AGL --> PERF & LST & CUR
```

## Interaction lifecycle (Subtext)

`Interactions::InteractionLifecycle` runs participants through `setup → preparation → production → postprocess → evaluation → finalization → closing`; each phase calls `handle_interaction_phase` on every participant dimension and publishes `subtext.events.interaction_phase_changed`, with a final `interaction_completed` event-store append. Phase events also drive `Clocks::PhaseClock`.

## Boot sequence (`Subtext.boot!`)

1. `Rez.register_handler("subtext", Routing::LocationHandler)` — `subtext:` URI scheme → `StackRegistry` resolution.
2. `ClockRegistry.ensure_defaults!` — registers `SystemClock(:system, 1.0s)`.
3. `Engines::TickHandler.subscribe!` — idempotent TickBus subscription.
4. Guise/Vent adapter + i18n location loading.

Backbeat adds: `Backbeat.boot!` / `ensure_musical_clock!` → `MusicalClock` registered on demand by `SessionBridge` before ticking.

## Where WritersRoom plugs in

`WritersRoom::SubtextBehaviorEngine` builds one `Workspace` per `Project`, registers a `Subtext::Agent` per `Character` (`subtext_agent_id = "character-N"`), seeds six dimensions (pref, identity, roles, cuffs, interaction_aware, loc) from the character profile, and uses `SubtextState` rows to snapshot/restore `dimension_state` + `effective_state` + `event_stream_cursor`. See [supplemental-narrative](supplemental-narrative.md).

## Key files

| Component | File |
|---|---|
| Agent | `lib/subtext/agent.rb` |
| Workspace | `lib/subtext/workspace.rb` |
| Profile/dimensions | `lib/subtext/profile.rb`, `base_dimension.rb`, `dimensions/` |
| Clocks & registry | `lib/subtext/clocks/` |
| Tick bus | `lib/subtext/tick_bus.rb` |
| Tick pipeline | `lib/subtext/engines/{tick_handler,collective_environment,contextual_behavior_engine}.rb` |
| Event store | `lib/subtext/events/{event_store,subtext_event}.rb` |
| Representations | `lib/subtext/representable.rb`, `representations/` |
| Routing | `lib/subtext/routing/` (Rez handler, StackRegistry, routers) |
| Interactions | `lib/subtext/interactions/` |
| MusicalClock | `lib/backbeat/musical_clock.rb` |
| Backbeat dims/reps | `lib/backbeat/dimensions/`, `lib/backbeat/representations/` |
| Session bridge | `lib/backbeat/session_bridge.rb` |

← [ARCHITECTURE](../ARCHITECTURE.md) · next: [album playback](diagram-album-playback.md)
