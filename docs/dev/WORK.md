---
type: spec
name: work-plan
title: WORK — Architecture & Work Spec (Final)
description: Namespace consolidation plan, tarot generation API contract, MED/lyric-studio/divination/WR directions, ArtDirector + Vybz long-term tracks
date: 2026-11-05
status: final
tags: [triptych, architecture, spec, namespace, roadmap]
related: [MED_TRACKER.md, SUMMARY.md]
---

# WORK — Architecture & Work Spec (Final)

Finalized spec derived from your 2026-11-05 brief. Nothing here is implemented — this is analysis, options, and the plan. **Decisions received so far:** D2 = `Triptych::Narrative` (deferred until the WR overhaul spec is revealed); D4 = absorb MED (partition + phases live in `MED_TRACKER.md`). Remaining open decisions D1, D3, D5, D6, D7 are defaults-in-place — confirm or override and we begin. ~~Blocking gate: new-repo initial commit~~ **landed 2026-11-06; MED absorption P0/P1/P3 done, P2 (beat analysis) in progress — see `MED_TRACKER.md` §6/§9 and `HANDOFF.md`.**

## Table of Contents

- [0. How to read this doc](#0-how-to-read-this-doc)
- [1. Tarot card generation — API contract](#1-tarot-card-generation--api-contract-immediate)
- [2. Namespace analysis & recommendation](#2-namespace-analysis--recommendation-first-order-of-business)
- [3. WritersRoom overhaul → into Triptych, renamed](#3-writersroom-overhaul--into-triptych-renamed)
- [4. MED: absorb, integrate, or retire](#4-med-absorb-integrate-or-retire)
- [5. Lyric studio absorption](#5-lyric-studio-absorption)
- [6. Divination: make it mean something](#6-divination-make-it-mean-something)
- [7. Dramatica → musical narrative framework](#7-dramatica--musical-narrative-framework)
- [8. ArtDirector agent (future)](#8-artdirector-agent-future)
- [9. Vybz (long-term)](#9-vybz-long-term)
- [10. Media generation integrations (long-term)](#10-media-generation-integrations-long-term)
- [11. Roadmap summary](#11-roadmap-summary)
- [Appendix A — The Phlex component style system](#appendix-a--the-phlex-component-style-system)
- [Appendix B — Measured facts this doc is built on](#appendix-b--measured-facts-this-doc-is-built-on)

---

## 0. How to read this doc

Each major section ends with what I need from you. The decision requests are collected here:

| # | Decision | Where discussed | Status |
|---|----------|-----------------|--------|
| D1 | Namespace plan: two-layer model (Triptych app + Subtext runtime) | §2.4 | OPEN — default: proceed |
| D2 | WritersRoom's new name | §3.4 | **DECIDED: `Triptych::Narrative`** — held until WR overhaul spec |
| D3 | Reversed card art: rotate-at-display vs generate both orientations | §1.8 | OPEN — default: rotate |
| D4 | MED direction | §4.3 | **DECIDED: absorb** — spec in `MED_TRACKER.md` |
| D5 | Single default deck vs multi-deck support in v1 | §1.9 | OPEN — default: single |
| D6 | Future namespace name for the musical-dramatica framework | §7 | OPEN — default: `Libretto` |
| D7 | Gem extraction timing (recommend: not now) | §2.6 | OPEN — default: not now |

---

## 1. Tarot card generation — API contract (immediate)

You're building a tarot card generator in an image-generation app (henceforth **"the Generator"**). Triptych needs to: request style variations of `data/tarot_prompts.yml`, bulk-generate card images, pull the results into `app/assets/images/`, and land them under canonical names without manual renaming.

### 1.1 Principles

1. **Triptych owns the card catalog.** `data/tarot_prompts.yml` is the canonical 78-card list (slugs, order, subjects). The Generator never hardcodes cards — it consumes the catalog.
2. **A manifest beats filename conventions.** Our current rename script infers card identity from generation *order* (pairs of `-0`/`-1` files). It works, but it's fragile. The contract's key upgrade: every generated deck ships with a `manifest.json` that states exactly which file is which card. Import becomes deterministic and order-independent.
3. **Jobs are async.** 78–156 image generations is a batch job, not a request/response.
4. **Local network, simple auth.** Bearer token; no OAuth ceremony.

### 1.2 The card catalog (source of truth)

Shared file shape — identical to the existing `tarot_prompts.yml` schema, so the Generator can consume it verbatim:

```yaml
styles:            # one style string per suit group (keyed: major, cups, swords, wands, pentacles)
frame: "..."       # shared composition frame (2:3 portrait, no text, etc.)
cards:
  major:
    the_fool: "subject text..."
    # ... 22 majors, the_fool → the_world
  cups:
    ace_of_cups: "subject text..."
    # ... 14 cards, ace → king
  swords: { ... }
  wands: { ... }
  pentacles: { ... }
```

Full prompt per card = `subject + " " + frame + " " + styles[suit_group]` (matching the file's own header comment). **A "style pack" is a new set of `styles` + optionally `frame` — the subjects never change.**

### 1.3 Endpoints (Generator side)

All responses JSON unless noted. `Authorization: Bearer <token>`.

**`GET /api/v1/catalog/expected`** → the card slugs the Generator should be able to produce (useful for self-check; optionally the Generator can accept the catalog via the deck request instead, see below).

**`POST /api/v1/style_packs`** — render a prompt-deck variation (no images):
```json
{
  "slug": "watercolor_noir",
  "styles": { "major": "...", "cups": "...", "swords": "...", "wands": "...", "pentacles": "..." },
  "frame": "optional override",
  "cards": ["the_fool", "ace_of_cups"],
  "base_catalog_url": "http://127.0.0.1:3006/trip/internal/tarot_prompts.yml"
}
```
Response: `200` with the composed prompts, one entry per card: `{ "slug": "the_fool", "prompt": "...", "components": { "subject": "...", "frame": "...", "style": "..." } }` — plus the rendered YAML body on `?format=yaml`. This is the "generate variations of tarot_prompts.yml" half of your ask: Triptych can save the response as a new prompts file (e.g. `data/tarot_prompts_watercolor_noir.yml`) for review before committing to generation.

**`POST /api/v1/decks`** — bulk-generate images:
```json
{
  "style_pack": { "slug": "watercolor_noir", "styles": { ... } },
  "cards": "all"  |  ["the_fool", "two_of_cups", ...],
  "orientations": ["upright"]  |  ["upright", "reversed"],
  "size": "832x1248",
  "format": "webp",
  "seed": 42,
  "callback_url": "optional http://127.0.0.1:3006/trip/internal/generator_events"
}
```
Response `202 Accepted`:
```json
{ "id": "deck_a1b2c3", "status": "queued", "status_url": "/api/v1/decks/deck_a1b2c3" }
```

**`GET /api/v1/decks/:id`** →
```json
{
  "id": "deck_a1b2c3",
  "status": "queued | running | complete | failed | partial",
  "progress": { "done": 71, "total": 78, "failed": 2 },
  "errors": [ { "card": "the_star", "message": "safety filter" } ],
  "result_url": "/api/v1/decks/deck_a1b2c3/result"
}
```
`partial` means some cards failed — the result still downloads with what succeeded; the manifest lists failures.

**`GET /api/v1/decks/:id/result`** → `application/zip` download:
```
watercolor_noir/
  manifest.json
  MAJOR/the_fool.webp
  MAJOR/the_magician.webp
  ...
  CUPS/ace_of_cups.webp
  ...
```

### 1.4 `manifest.json` — the critical piece

```json
{
  "style_pack": "watercolor_noir",
  "generator": "flux-1.1", "seed": 42,
  "generated_at": "2026-11-05T18:00:00Z",
  "size": "832x1248", "format": "webp",
  "cards": [
    { "slug": "the_fool", "suit_dir": "MAJOR", "orientation": "upright",
      "file": "MAJOR/the_fool.webp", "prompt_hash": "sha256:..." },
    { "slug": "the_fool", "suit_dir": "MAJOR", "orientation": "reversed",
      "file": "MAJOR/the_fool-rev.webp" }
  ],
  "failures": [ { "slug": "the_star", "reason": "safety filter" } ]
}
```

Rules: slugs exactly match the catalog (`the_fool`, `ace_of_cups`, …). Suit dirs exactly `MAJOR`, `CUPS`, `SWORDS`, `WANDS`, `PENTACLES`. Reversed files carry the `-rev` suffix (if generating both orientations — see D3). `prompt_hash` lets us detect when a card was generated against a stale prompt.

### 1.5 Triptych-side import

New script `scripts/import_card_deck.rb <deck.zip> [--style-dir=NAME]`:

1. Unzip; parse `manifest.json`.
2. Validate: every manifest card exists in `tarot_prompts.yml`; no duplicate card+orientation; files exist on disk; expected counts (22 + 14×4 per orientation).
3. Copy into `app/assets/images/` — v1: **replaces the default deck** at the canonical paths (`MAJOR/the_fool.webp` etc.), so every existing surface (readings, spreads) picks it up with zero view changes. v2 (multi-deck): into `app/assets/images/decks/<style_slug>/…` (see D5).
4. Report: imported counts, replaced counts, failures, prompt-hash mismatches.

The existing `scripts/rename_tarot_images.rb` remains as the fallback for order-only deliveries (no manifest), but the contract prefers manifests.

### 1.6 Open contract details to confirm on your side

- Callback vs polling: I included both (callback_url optional + status polling). If the Generator prefers pure polling, drop the callback — Triptych will poll.
- Batch size / concurrency limits worth stating in the Generator's docs so Triptych doesn't hammer it.
- Should `POST /decks` accept `cards: "all"` plus exclusion list (`"except": [...]`)? Nice-to-have.

### 1.7 Decision D3 — reversed card art

The prompts file says "reversed cards: rotate the finished art 180 degrees at display time" — but our current 156 assets were generated as **distinct upright + reversed art** (your 2-at-a-time generation). Options:

- **A. Generate one orientation, rotate at display.** Half the generation cost; display code adds `transform: rotate(180deg)` for reversals. Matches the original prompts-file intent.
- **B. Generate both orientations (current state).** Doubles cost; art can differ meaningfully; no display change needed.

Recommendation: **A for new style packs**, with the contract supporting both (`orientations` array). Our display layer change is one CSS class either way.

### 1.8 Decision D5 — deck versioning

- **v1 single deck:** import replaces the default deck everywhere (simplest; readings/spreads views unchanged).
- **v2 multi-deck:** `decks/<style>/…` paths + a style selector (per-listener or per-album) + views gain a deck parameter.

Recommendation: v1 now, v2 when there's a second finished deck worth choosing between.

---

## 2. Namespace analysis & recommendation (first order of business)

### 2.1 What's actually there (measured)

`lib/` top-level branches:

| Branch | Files | Lines | What it is |
|---|---|---|---|
| `lib/writers_room` | 57 | 7,813 | Narrative engine: tarot/divination/dramatica engines, LLMKit, directable, CLI, editor |
| `lib/subtext` | 76 | 4,620 | Behavioral runtime: agents, profiles, dimensions, representations, clocks, tick bus, workspaces |
| `lib/triptych` | 8 | 998 | Engine core: divination (Dealer/AxisMapper/TracksetResolver), ingest, render, splice |
| `lib/blish` | 8 | 886 | Publishing client for Writebook (vendored from workspace/blish) |
| `lib/backbeat` | 8 | 670 | Music layer: musical clock, tempo/section/energy dimensions, session bridge |

Plus `app/` trees: `app/{models,controllers,channels,jobs,services,helpers,javascript}/writers_room`, `app/models/blish/publication.rb`, and the `app/{components,controllers,models,services,channels,jobs}/triptych` trees. `code_reference/` holds read-only copies of related gems (vent, REZ, DEEZ) — not live code. `prj/` holds prototypes (lyric_studio, fractal-almanac).

### 2.2 The dependency graph (measured cross-references)

```
        ┌─────────────────────────────────────────┐
        │                Subtext                  │   generic behavioral runtime
        │  (gem-grade: needs vent, reg, rez,      │   (external gems, vendored refs in code_reference/)
        │   guise, local_bus; boots via Subtext.boot!) │
        └──────┬──────────────────┬───────────────┘
               │ extends           │ boots + bridges
        ┌──────▼──────┐     ┌──────▼──────────┐
        │  Backbeat   │     │   WritersRoom   │   domain layers
        │  (music)    │     │  (narrative)   │
        └──────┬──────┘     └──┬──────────┬──┘
               │ bridges       │ uses     │ publishes via
        ┌──────▼───────────────▼──┐   ┌───▼─────┐
        │        Triptych         │   │  Blish  │   app layer + Writebook client
        │  (Dealer → WR tarot)    │   └─────────┘
        └─────────────────────────┘
```

Measured coupling is light and **one-directional**: `Backbeat::` referenced in only 2 files outside its lib; `Subtext::` in 11 app files + 1 WR file; `Blish` in 9 files; `WritersRoom::` in 7 Triptych files (mostly the Dealer→SpreadEngine runtime dep); `Triptych::` in only 2 WR files. Nobody reaches backwards. This is genuinely layered code — the problem is five top-level namespaces for what is really **one app + one runtime**.

### 2.3 Options considered

- **A. Status quo + documentation.** Zero churn, but the confusion you're feeling remains: five "branches," three of which sound like external libraries but aren't.
- **B. Everything under `Triptych::*`.** One tree, but `Triptych` becomes massive (as you noted), and it buries the one genuinely reusable layer (Subtext) inside app code.
- **C. Two layers: Triptych (app) + Subtext (runtime).** Domain layers fold into Triptych with their own sub-namespaces; Subtext stays top-level as the single shared runtime with a documented API surface.
- **D. Extract Subtext/Backbeat/Blish as standalone gems.** Cleanest boundaries on paper; worst for your workflow (multiple editors/repos) and premature before the WR overhaul and MED decisions.

### 2.4 Recommendation — Option C (decision D1)

**Target shape:**

```
Triptych::                    # the engine: sessions, albums, catalog, render, ingest
Triptych::Divination::        # (existing) dealer, axis mapper, trackset resolver
Triptych::Backbeat::          # ← lib/backbeat (name kept, nested)
Triptych::Publishing::        # ← lib/blish + app/models/blish
  WritebookClient, Publisher, Importer, ManifestGenerator, ...
Triptych::<WR-NEW-NAME>::     # ← WritersRoom, moved as PART OF its overhaul (§3)
Subtext::                     # top-level runtime stays (the future gem boundary)
```

`lib/` goes from five branches to **two**: `lib/triptych` (the app) and `lib/subtext` (the runtime). Everything else becomes sub-namespaces. Rationale:

- **Backbeat** is Triptych-specific music behavior (session bridge, spread-driven dimensions) built on Subtext — it belongs inside the app namespace, name preserved for continuity.
- **Blish** is a client for one external app. Demoting it to `Triptych::Publishing` kills the "is this a library?" ambiguity you flagged, and its AR model (`app/models/blish/publication.rb`) moves to `app/models/triptych/publishing/`.
- **WritersRoom** migrates inside its overhaul (§3) rather than now — renaming it twice is waste; one scripted move when the new name exists.
- **Subtext** stays top-level because it *is* a runtime with gem-grade dependencies (vent, reg, rez, guise, local_bus), is consumed by two domain layers, and is the only piece plausibly shared with other apps (Writebook, Vybz tooling, the Generator). We give it a documented public-API surface now (§2.5 step 4) so a future extraction is a folder-move + gemspec with zero call-site churn.

### 2.5 Migration plan (scripted, staged)

Each stage is independently shippable; order matters.

1. **Stage 1 — Blish → `Triptych::Publishing`** (≈ half day). `git mv lib/blish lib/triptych/publishing` + module rewrite (`module Blish` → nested under `Triptych::Publishing`), move `app/models/blish` → `app/models/triptych/publishing`, update the 9 referencing files + `lib/writers_room.rb` require + WR's `Blish.register_source(:writers_room)`. Provide a compat alias (`Blish = Triptych::Publishing`) initially, remove after one green suite.
2. **Stage 2 — Backbeat → `Triptych::Backbeat`** (≈ half day). Same mechanics; `lib/backbeat.rb`'s explicit require chain dissolves into the engine's Zeitwerk setup. 2 external referencing files updated. Keep `Backbeat.boot!` semantics (registers the `:musical` clock).
3. **Stage 3 — WR move with overhaul** (§3; 1–2 days mechanical work inside that effort).
4. **Stage 4 — Subtext API surface freeze** (≈ half day, docs only). Write `lib/subtext/README.md` defining the public API (boot!, configure, Agent, Profile, BaseDimension, Clocks, Representations, TickBus, Workspace) and mark everything else `@api private`. This is the gem boundary on paper, without the gem.

Mechanics every stage shares: `git mv`, scripted module-nesting rewrite, Zeitwerk path alignment, boot-file require updates, full unit suite + boot smoke + curl of `/trip` surfaces (spread, catalog, albums, stage, readings), then remove compat aliases.

### 2.6 Extraction estimates (decision D7 — recommend: not now)

If we ever want standalone gems (post-overhaul, post-MED-decision):

| Gem | Effort | Notes |
|---|---|---|
| Blish → `triptych-publishing` or `writebook-client` | ~0.5–1 day | 8 files; drop the AR model or make it optional |
| Backbeat → `triptych-backbeat` | ~1–2 days | depends on a Subtext gem existing first |
| Subtext → `subtext` gem | ~2–4 days | must release/vendor vent, reg, rez, guise, local_bus (currently reference copies); decouple ActiveRecord usage in adapters |
| WritersRoom | not recommended | you've already chosen absorption into Triptych |

Total ~4–7 days plus permanent multi-repo coordination. Your workspace argument wins today; the API-surface freeze (Stage 4) keeps the door open at near-zero cost.

---

## 3. WritersRoom overhaul → into Triptych, renamed

### 3.1 Direction (confirmed by you)

WR gets a significant overhaul, will be tightly coupled to Triptych, and moves **into** the Triptych namespace under a new name (so it's not confused with the narrative engine it originated from).

### 3.2 What moves (inventory)

- `lib/writers_room/**` (57 files) — engines (divination, tarot, dramatica, triptych), LLMKit, directable, CLI, editor, config
- `app/{models(18), controllers(13), channels(3), jobs(2), services(15+), helpers, javascript}/writers_room`
- `config/routes.rb` (WritersRoom::Engine routes) — folds into the engine's routes or stays a namespaced scope
- `lib/writers_room.rb`'s `WR = WritersRoom` alias — becomes `WR = Triptych::<NewName>` during transition
- The Dealer's runtime dep (`WritersRoom::Engines::Tarot::SpreadEngine`) — becomes internal to Triptych; **punchlist P2-2 (decouple Dealer from WR) resolves itself** during this move
- 35 WR test files under `test/`
- 17 WR-era migrations in `db/migrate/`

### 3.3 Mechanical decisions inside the move

- **Tables:** keep `writers_room_*` table names with explicit `self.table_name` on the renamed models (zero data risk); rename tables later via a boring migration if the new name demands it.
- **Cable channels:** `WritersRoom::*Channel` class names appear in frontend subscriptions (`app/javascript/writers_room/`) — rename both sides in one commit.
- **Importmap:** 11 `wr_*` pins — re-point, keep the pin names to avoid JS churn.
- **Blish source registration** `:writers_room` — re-register under the new namespace identifier (this is an external contract with Writebook, so version it rather than silently rename).

### 3.4 Decision D2 — the new name: **DECIDED**

**`Triptych::Narrative`** — chosen 2026-11-05. Rejected candidates: `Mythos` (too cute), `Storycraft` (workmanlike but vague). The migration itself is **held**: you'll spec the WR overhaul first and the namespace move happens as its first commit (see §3.5), not before. Rationale for holding rather than a two-step rename: no double churn on channels/importmap/JS, and the overhaul gets written in its final home.

### 3.5 Sequencing note

Do the namespace move as the **first commit of the overhaul**, not the last — the overhaul's new code then lands directly in its final namespace, and the mechanical move gets its own clean verification (suite + boot + curls) before any behavior changes.

---

## 4. MED: absorb, integrate, or retire

### 4.1 What MED actually is to Triptych today (measured)

- **An index**: `catalog.db` (SQLite) that `bin/rails triptych:sync` (MedSync) reads to upsert `triptych_works/takes/stems`.
- **A file location service**: every take's `master_path` points into the `HQ/STUDIO/MED` tree on local disk.
- **Bypassed at runtime**: `TracksetResolver` queries `catalog.db` *directly* via SQLite (read-only), and StreamsController serves segments off local files. The MED *app process* is not in the serving path.

In other words: Triptych already treats MED as a database + a directory. The app layer of MED (its UI, reconciler workflows, whatever else) is what's undecided.

### 4.2 Options

| Option | Pros | Cons |
|---|---|---|
| **1. Standalone server (status quo)** | Isolation; reconciler UI available | Another process/point of failure (your words); **no other app depends on it** |
| **2. VAMP asset server** | One Rails app to run; shared by VAMP engines | Grows VAMP's already-heavy boot (~4.2 GB); Triptych gains a runtime dependency on the whole host |
| **3. Absorb into Triptych** | Matches reality (direct SQLite + local files); kills a process; the sync task already does the index job | Loses MED's app-side workflows until re-implemented; `catalog.db` schema becomes a Triptych contract |

### 4.3 Verdict — DECIDED: absorb (spec moved to `MED_TRACKER.md`)

Vendor copy inspected (2026-11-05): MED is a standalone **Itsi/Ruby** server (not Rails, port 3001) = an SQLite `catalog.db` + a `catalog/media/` file tree + an ingest/classify pipeline + a Python `beat_analyzer` sidecar + an HTTP API + React prototypes. Triptych already bypasses the whole app layer — it reads `catalog.db` **directly** (MedSync + TracksetResolver SQL) and serves segments off local disk. The HTTP API is unexercised.

In the four-server landscape (WL = code, WB = text, **VAMP = the media/audio slot**, MED = the open question) VAMP already *is* the media server — so MED doesn't earn a standalone slot. The partition and phase plan (P0–P5) live in **`MED_TRACKER.md`**: ingest/classifier/beat-analysis/Suno-importer → Triptych engine; storage-tiers/URI-resolver/catalog-API → VAMP media layer (outlined, spec later when VAMP is in context); React prototypes + deprecated catalog + placeholders → archive.

---

## 5. Lyric studio absorption

### 5.1 What's there (cost bug confirmed)

`prj/lyric_studio/` (now under `.archive/prj/` — outside the repo) is a Phlex UI (workspace / writing_mode / revision_mode / sidebar / header components) + `AIService` + word/line/relationship models. The API-credit problem is exactly as you remembered: `suggest_words` issues **one LLM call per word** (`chat_completion` per suggestion request, via SavvyOpenrouter with LLMKit profiles) — a full lyric analysis naturally becomes hundreds of calls.

### 5.2 Plan

- **Keep** the Phlex front-end as the starting surface, as you said.
- **Rewrite the service layer for batching** (the near-term fix even before the WR move): one structured call per stanza/section that returns all word-suggestions, rhyme candidates, and relationships in a single JSON payload; client-side debounce; cache by line-hash so revisits don't re-bill; a `--dry-run`/cost-estimate mode.
- **Absorb** under the WR-to-be namespace (§3) — lyrics become the narrative foundation, and generation flows through the WR process + divination systems, per your brief.
- Long-run most of the service code is rewritten anyway; treat the current `AIService` as the reference implementation for prompt shape.

---

## 6. Divination: make it mean something

### 6.1 How it works today (measured)

The full chain, end to end:

1. **Draw** — `SpreadsController#draw` → `Dealer.draw(anchor, hexagram_state)` → WR's `Tarot::SpreadEngine.generate_spread` (Deck + SpreadBuilder + AlignmentResolver; hexagram *changing lines* select the spread template; the `Dramatica::Integration::UniversalTranslator` maps suits to narrative domains inside the WR engine).
2. **Map** — `AxisMapper.map_spread`: suit → domain constraints (wands→rhythm/drums-energy, cups→voice/require_vocal, swords→texture/fx-stems/risky-grades, pentacles→foundation/tight-tempo); card type → selection (major→work, court→voice, minor→beat); minor rank → density (sparse→dense); **reversals invert constraints** (vocal→instrumental, full→stripped, adds risky grades, halftime/doubletime); five phases (opening→resolution) each bias energy and transition-slot weights; anchor suit sets meter (wands/pentacles lock 4/4 unless reversed).
3. **Query** — `compose_pool_query` → `TracksetResolver` runs **direct SQL against MED's `catalog.db`** (type in song/cover/remix/mashup, bpm bounds, time signature, vocal-stem existence, title LIKE).
4. **Session** — `SessionPhase` advances phases by elapsed time; per-phase queries merge phase constraints; the recommend Dealer filters candidate seams against the pool query (energy windows, grades, vocal, section kinds, works).
5. **Behavior** — the initial spread sets the Backbeat dimensions (energy / tempo / section) that drive the musical clock and session bridge.
6. **Curated layer** — `/trip/readings` (the 15 hand-written song readings) is currently static content, imported from markdown.

### 6.2 Findings (the refurbishment backlog)

- **Dead constraint:** `compose_pool_query` pushes `query[:works] << axis[:archetype_key]` for majors — i.e. it matches work *titles* against **card names** ("The Lovers"). Almost no work is named after a card, so the works filter is effectively inert. Either wire majors to a real work-selection signal or remove it.
- **Energy is post-filtered from per-track JSON files** (`transient_map_path` read per candidate) — the code even carries a TODO to promote energy to a DB column. This is the first thing to fix for meaningful energy arcs.
- **Cooldown is in-memory** (`@last_spread_at` resets on process restart); the DB `expires_at` exists and should be authoritative.
- **TracksetResolver couples Triptych to MED's schema** — addressed by §4 either way (absorb or keep).
- **Hexagrams only choose the template** (changing lines → spread shape). The song-readings use hexagrams as *stance*; the daily draw could too (a one-line-to-axis modulation is a small, high-flavor win).
- **The whole chain is a stylized RNG until the works/themes link exists** — the readings file itself tells us the intended bridge: *suit as domain, court as voice, major as the turn, pip as scene, hexagram as stance.* Nothing today connects a "Five of Cups" phase to songs about loss, because nothing tags works by theme.

### 6.3 The target experience (per your brief)

- **Playlist structure** — already real (phases, energy arcs, meter locking). ✓ mostly working.
- **Genre/style/performance traits** — partially real (stem biases, grades, arrangement bias, density). Needs the energy-column fix and richer trait tags on takes.
- **Narrative trajectory** — the missing layer: works tagged with narrative themes (derived from lyrics via the lyric-studio→WR analysis), so spread cards select *meaning*, not just audio features. The curated readings are the prototype for these mappings; WR generation makes them dynamic.
- **Per-listener customization** — WR's memory models (`app/models/writers_room/memory/*` — common/event/formation/meta/preset) are the natural store for listener narrative state: interactions and feedback accumulate into a profile that biases future draws and eventually personalizes generated readings. This is the "divination with purpose" endpoint state: the spread becomes a query into the listener's own story.

### 6.4 Refurbishment order (after §2/§3 land)

1. Energy → DB column; kill per-file JSON reads.
2. Fix or remove the dead `works:` constraint.
3. DB-authoritative cooldown.
4. Hexagram lines → axis modulation (small mapping table).
5. Theme tags on works (from lyrics analysis) + majors/courts select by theme.
6. Listener memory bridge (WR memory models ← session outcomes).
7. Readings generation through WR (replaces the static markdown import over time; keep the curated set as ground truth to validate generation against).

### 6.5 Fractal almanac's role

`prj/fractal-almanac/` is a Gemini/Vite prototype (astrology/timewave UI). Keep it as the interaction reference for how temporal divination *feels*; the production version would be a Triptych module contributing time-varying biases to pool queries (astrological "weather" modulating energy/genre preferences over a listening season). Not integrated until §6.4 items 1–5 exist.

---

## 7. Dramatica → musical narrative framework

`lib/writers_room/engines/dramatica` stays **untouched short-term** (your call, agreed — it's screenwriting-grade machinery, over-deep for musical narrative, and the tarot engine's only live use of it is the UniversalTranslator).

Future: build the musical equivalent — dramatica's concepts (throughlines, archetypes, story points, signposts) map naturally onto album/track/section/lyric structures — and reintegrate **under a new namespace** (decision D6). Candidates: `Triptych::Libretto` (my pick — a libretto is literally the text driving a musical work), `Triptych::Songcraft`, `Triptych::Musica`. The WR overhaul (§3) should keep the dramatica engine loadable but quarantined behind the future namespace boundary so this extraction is cheap when you want it.

## 8. ArtDirector agent (future)

Recorded as next-steps per your brief. Scope when built:

- Owns album artwork, song images, and visual cohesion across surfaces; coordinates with the tarot-generation API (§1) for card art.
- Exposes an HTTP endpoint for **prototyping design systems and layouts** — a portfolio service: POST a brief, get back rendered options (token palettes, layout comps, typography studies) that can be previewed against real Triptych surfaces and promoted to production tokens.
- Natural home: `Triptych::ArtDirection`, built on the Subtext agent runtime (§2.4) once the WR overhaul lands; LLMKit provides the model plumbing.
- The concrete hook into today's code: formalize the Night Cyclorama tokens (currently copied per-view — see Appendix A) into a single token source the ArtDirector can version and A/B. That token extraction is the one piece of prep work worth doing early, because every future art decision builds on it.
- **Style modules & icon packs (asked 2026-11-05):** the mechanism is already supported by the current pattern — extract each view's `css` method into an includable `Triptych::Themes::<Name>` module (theme switch = `include` a different module or a `theme:` param on the view), and icon packs as registry modules (`Triptych::Icons::Lucide` / `Icons::Custom` resolving `icon(name)` → inline SVG) with a `pack:` param. Same decoupled philosophy: per-view composition, shared token source. This formalization lands as part of ArtDirector prep or as a small standalone cleanup, whichever comes first.

## 9. Vybz (long-term)

External in-house gem (agentic music production + Reaper automation via OSC/Reascript). Not part of Triptych; no API exists yet; the library itself needs updates first — all per your brief, confirmed by the codebase (Vybz appears only in docs/skills here). When it's ready: a thin client adapter (`Triptych::Studio::VybzGateway` or similar) following the same pattern as the Writebook client (§2.4) — Triptych sessions/albums out, rendered stems/DAW projects back. No work now; noted so the namespace plan reserves `Triptych::Studio` for it.

## 10. Media generation integrations (long-term)

Audiobooks, podcasts, games, and entertainment media via the WR engine (post-overhaul): TTS + music/audio generation model clients behind the LLMKit-style profile system, with the narrative engine orchestrating. All of it sits on top of §3 + §6 outcomes — nothing to do now beyond keeping LLMKit's client abstraction clean.

## 11. Roadmap summary

**Near-term (after your decisions):**

1. §2 Stage 1+2: Blish → `Triptych::Publishing`, Backbeat → `Triptych::Backbeat` (~1 day, scripted).
2. §2 Stage 4: Subtext API-surface freeze (docs).
3. §1: hand this spec to the Generator app; triptych side adds `import_card_deck.rb` when the API exists (~0.5 day).
4. §4/`MED_TRACKER.md`: vendor teardown complete → absorb decided. Track phases P0–P5 there.
5. New-repo baseline: `.gitignore` rewritten for the clean initial commit (dotfiles/dotfolders excluded; `vendor/` + media + DBs excluded; `docs/`/`skills/`/`scripts/`/`data/` tracked); load-bearing `data/tarot_prompts.yml` + `data/song_readings.md` restored from `.archive/`. **You commit, then we start MED_TRACKER P0.**

**Intermediate:**

6. §3: WR overhaul + move into `Triptych::<NewName>` (mechanical ~1–2 days inside the effort).
7. §5: lyric-studio absorption + batched LLM services (cost fix is independently shippable earlier).
8. §6.4 items 1–4: energy column, works constraint, cooldown, hexagram modulation.
9. §6.4 items 5–6: theme tags + listener memory bridge.

**Long-term:** §7 musical-dramatica framework · §8 ArtDirector (token extraction is the early prep) · §9 Vybz gateway · §10 media-gen integrations.

---

## Appendix A — The Phlex component style system

Triptych's front end is **Phlex components, one self-contained HTML document per surface, zero Rails layouts, zero shared stylesheets**.

- **Views** live in `app/components/triptych/views/*.rb` as `Phlex::HTML` subclasses. Each defines `view_template` → full `doctype/html/head/body`. Controllers render them with `render html: Views::X.new(...).render_in(view_context), layout: false`. This is why every page is portable — the view *is* the page.
- **Styling is a per-view `css` method** emitting a `<style>` block with the **Night Cyclorama tokens** copied in: near-black night background (`#04040a`), ink (`#e8f4ff`), ember accent (`#ffb45e`), indigo links (`#3d5290`), rose for reversals (`#e08aa5`); `Saira Stencil One` for display type, `IBM Plex Mono` for everything else; deliberately tiny sizes (0.5625–0.875rem), wide letter-spacing, uppercase labels. Duplicating tokens per view is an explicit convention (the albums view's header comment says so) — no shared-file edits, so any surface can be restyled or extracted without collateral damage.
- **Rails helpers** come through `view_context` (`view_context.image_path(...)` for Propshaft asset URLs, `form_authenticity_token` for forms). Raw HTML/CSS goes through `Phlex::SGML::SafeValue`.
- **Behavior** is Stimulus controllers under `app/javascript/triptych/controllers`, wired via the engine's importmap; views mark up `data-controller`/`data-*` attributes and the JS owns interaction.
- **Trade-off to know:** the copied-token convention means a design change touches N views. That's the cost being bought: zero coupling between surfaces. The ArtDirector track (§8) formalizes tokens into one versioned source without abandoning per-view encapsulation — same pattern, single source of truth.

## Appendix B — Measured facts this doc is built on

- lib sizes/coupling: §2.1–2.2 (counts via `find`/`grep`, 2026-11-05).
- Boot wiring: `lib/triptych.rb` (requires writers_room first; Zeitwerk pushes only `lib/triptych`), `lib/writers_room.rb` (gem-style loader; `WR = WritersRoom` alias), `lib/subtext.rb` (runtime; deps: local_bus, guise, vent, reg, rez), `lib/backbeat.rb` (explicit require chain; registers `:musical` clock), `lib/blish.rb` (vendored publishing client).
- Divination chain: `app/controllers/triptych/spreads_controller.rb`, `lib/triptych/divination/{dealer,axis_mapper,trackset_resolver}.rb`, `app/services/triptych/phases/session_phase.rb`, `app/services/triptych/recommend/dealer.rb`, `lib/writers_room/engines/tarot/spread_engine.rb`.
- Lyric-studio cost pattern: `prj/lyric_studio/ai_service.rb` (per-word `chat_completion`).
- Dramatica location: `lib/writers_room/engines/dramatica/` (+ deconstructed reference in `data/profilers_deconstructed/`).
- MED runtime relationship: `lib/tasks/triptych_sync.rake`, `TracksetResolver` direct SQLite, `master_path` local-disk pointers.
- MED inspection: `vendor/MED/` (gitignored local copy) — inventory + partition in `MED_TRACKER.md`.

---
*Finalized by Cascade 2026-11-05. D2 + D4 decided; D1/D3/D5/D6/D7 default to the recommendations unless overridden. Next gate: new-repo initial commit.*
