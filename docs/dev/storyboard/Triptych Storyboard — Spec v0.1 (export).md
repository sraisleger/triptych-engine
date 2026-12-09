# Triptych Storyboard — Spec v0.1

*Handoff spec for the coding agent · written 2026-12-07 from a read-through of `sraisleger/triptych-engine@main` (CHECKPOINT.md 2026-12-06, DESIGN\_SYSTEM\_REFERENCE.md, concept bible, three dream-map PDFs, Radio::Break/Schedule/Lane/MediaGen sources). Not verified by booting the app; Darkroom and the VAMP host are not in the repo — see §11.*

## 0. Read this first

**What this is.** A storyboard editor/generator at `/trip/storyboard` for the silent-film "dream-maps": three realms (Meantime, Blind Love Atheist, Entropy and Atrophy), the same 17 songs in each, stills first, timed to the album audio, exportable as a short animatic video.

**The one idea to hold.** The Radio Break system is the template. A break is content *anchored to a song* (`song_key`), *scoped to a channel* (lane), born as a **draft**, and only **approved** content ever reaches the listener. A storyboard Frame is the visual twin of a Break. Copy that pattern (STI over `objs`, no new tables, draft→approved gate, a library/operations surface, a job-based generator) instead of inventing a new one.

**"Mostly a UI upgrade" — mostly true, not entirely.** Already in the tree and reusable as-is: `Adapters::MediaGen` (Darkroom `image_generator`), `Triptych::Prompts` builder, `Triptych::LLM`, `Playlists::Lane/Item` + `Waveform`, `Radio::SongKey`, `Stylesets` (all three realms exist), `FfmpegHelper`, the Break controller/view pattern. Net-new backend, small but real: four STI classes, a plate generator + file storage, a timing snapper, an ffmpeg animatic exporter. Everything else is UI.

**Do not start with the UI.** Build in the order in §9 (model → editor with uploads → generation → timing → triptych row → export → player hook). Each phase is usable on its own.

## 1. Concepts (the vocabulary — keep it exact)

| Term | Meaning | Notes |
| --- | --- | --- |
| **Board** | One realm's storyboard (Meantime / Blind Love Atheist / Entropy and Atrophy). | Maps 1:1 to a radio channel = a `Playlists::Lane`. |
| **Scene** | One song's chapter *within one realm* — the dream-map "card": intertitle, visual motif, anchors, elsewhere cue. | **Order-free.** Alphabetical for lookup only. |
| **Frame** | A timed visual slot inside a Scene. Default: one Frame that holds for the whole song. | Has status draft / approved / retired. |
| **Plate** | One image candidate for a Frame: generated, uploaded, or a stub placeholder. | A Frame has a stack of Plates; one is *active*. ("Take" is taken by the audio domain.) |
| **Anchor** | A locked recurring element of a realm (the drifter, brass ticket, indigo veil…) with optional reference image. | Lives on the Board; injected into every prompt. |
| **Soundtrack** | The timing reference: a lane (sequence of songs), a single song, or a finalized Cut. | Frame times are song-relative milliseconds. |
| **Sequence** | A *projection* of a Board onto a soundtrack's current order. | Not stored. Recomputed from lane order. |

> **Naming trap.** `WritersRoom::Scene` / `wr_scene_id` is legacy narrative code (punchlist P2-1, pending removal). `Triptych::Storyboard::Scene` is unrelated. Never reference WritersRoom from storyboard code.

**Invariants from the concept bible (the editor must enforce or lint these):**

1. No fixed order. Any shuffle of any 5 scenes in a realm must still work → no scene may depend on its neighbours.
2. Stills first. An ungenerated scene is a **held frame, not a hole** (see fallback chain, §8). All stills in a realm before any animation.
3. Lyrics are weather, not plot. Prompts derive from the *visual motif*, never from lyric text.
4. Mid-song realm switch must rhyme: same object, same side of frame, opposite state (flood for dust, procession for train).
5. Entropy: the two leads never meet in flesh — reflections only.
6. No scene resolves the story. The three exits (train / boat / Eye) are portals, not endings.

## 2. Decisions (with rationale — overrule any you disagree with)

**D-1 Scenes are order-free; the timeline is a projection.** A classic storyboard is a linear strip. This content is explicitly not linear: lanes reshuffle, every listen may differ. So the primary organizing unit is the **song**, and "sequence" is a read-only view over the current lane order. *Pushback:* do not build a drag-to-reorder scene strip as the main UI — it would store an order the product says doesn't exist.

**D-2 Default frame aspect is 9:16, configurable per Board.** The existing stills in `docs/design/*.webp` are 1152×2048 portrait and the player is a phone-first web/iPhone app. A 16:9 default would mean cropping every plate. 16:9 stays available per Board for later video.

**D-3 No new tables; STI over `objs`/`conxs`.** Matches Operator Decision OD-4 / CHECKPOINT anti-drift rules ("No new tables — objs/STI", "no new migrations without VAMP-context sign-off"). Model code follows `Radio::Break` exactly (`data_attr`, `scope`, vocabulary validations, `SchemaBridge.ensure_models!` header).

**D-4 Draft → approved gate, same as Breaks (rule 6).** Generated and uploaded plates land as drafts. Only an *approved* Frame's *active* Plate may be served to a player.

**D-5 Lives at `/trip/storyboard`, not inside `/trip/lab`.** The concept bible says the editor is "built into Triptych Lab", but `Lab` is documented as a non-user-facing styleset proving ground. Keep Lab as the sandbox; the editor is a first-class surface with its own nav entry. The editor *consumes* the Lab's stylesets.

**D-6 Board wears its realm's styleset; chrome stays Night.** The Board page injects `Triptych::Stylesets` entry for the realm (`meantime` / `blind_love` / `entropy`); the control surface (nav, status bar, generation controls) uses the Night Cyclorama tokens. Token *names* never change (DESIGN\_SYSTEM\_REFERENCE §9). No new CSS framework, no ERB, no Tailwind.

**D-7 The Frame is the one permitted rectangle.** DESIGN.md's No-Rectangle rule exists to keep chrome light-and-lettering. A storyboard is necessarily rectangles of imagery; the exception already exists for the media-frame hairline. Everything *around* the frames (buttons, panels, rails) stays text, lines and circles.

**D-8 v1 "video" = animatic, not generative video.** The deliverable is stills + intertitles + audio rendered by ffmpeg (holds, dissolves, slow pushes). Frames have a reserved `clip` kind and `motion_note` so generative motion can slot in later, but no video model integration in v1. Rationale: stills-first rule, tight budget, and no video tool slug is visible in the repo.

**D-9 Generation is async and cost-gated: canary → batch.** Reuse the canary pattern from `Production::Workflow`: generate one plate, approve it, then offer "generate the remaining N" with an estimate. Dev default is the cheap/free model tier (OD-2).

**D-10 Frame times are integers in song-relative ms, with optional snapping** to the song's detected sections or beats. Absolute (sequence) time is always computed, never stored — otherwise a lane reshuffle corrupts the board.

## 3. Data model (all `Obj` STI, namespace `Triptych::Storyboard`)

Place under `lib/triptych/storyboard/`, mirroring `lib/triptych/radio/`. Each file begins with `Triptych::SchemaBridge.ensure_models!`.

```ruby
Board  < ::Obj   # frmt "board"
  parent_id  -> Playlists::Lane id (nullable soft ref; realm may precede its lane)
  name       "Meantime"
  data:      realm            "meantime"|"blind_love_atheist"|"entropy_and_atrophy"
             styleset_key     "meantime"|"blind_love"|"entropy"   # keys in Triptych::Stylesets
             aspect           "9:16"
             style_bible      free text, prepended to every prompt
             palette          ["#ff6b2b", ...]
             default_model    Darkroom model_slug (nil = tool default)
             soundtrack       { kind: "lane"|"song"|"cut", ref_id: "..." }

Anchor < ::Obj   # frmt "anchor", parent_id -> Board
  name       "brass ticket"
  data:      kind (character|object|place|palette), prompt_fragment,
             reference_asset_path (optional), locked (bool)

Scene  < ::Obj   # frmt "scene", parent_id -> Board
  name       song title
  data:      song_key         # Radio::SongKey — the join to lane items and to breaks
             intertitle       "Cut the strings. Keep the road."   # or "[No words. The distance says it.]"
             visual_motif     one-paragraph still-first description
             motif_tags       ["STRINGS","QUEEN","ROAD"]
             theme_label      "ESCAPE / STRINGS"
             anchor_names     ["brass ticket", ...]    # which Board anchors appear
             elsewhere        text: the same object in the other two realms
             portal           "train"|"boat"|"eye"|nil
             threads          { "ring": "on the rail", ... }       # cross-realm thread state
             still_prompt     optional override of the composed prompt
             motion_note      only if animated later

Frame  < ::Obj   # frmt "still"|"title_card"|"clip"(reserved), parent_id -> Scene
  seq        order within the scene
  status     draft | approved | retired     # only approved is served
  data:      start_ms, end_ms           # song-relative; end_ms nil = hold to end of song
             snap                       # { to: "section"|"beat"|nil, section_id: }
             active_plate_id
             intertitle                 # { text, in_ms, out_ms, position } (nil = use Scene default for the whole frame)
             prompt                     # frame-level override
             transition_in              "cut"|"dissolve"|"fade_black"
             motion                     "hold"|"slow_push"|"slow_pull"   # animatic only

Plate  < ::Obj   # frmt "generated"|"upload"|"stub", parent_id -> Frame
  status     pending | ready | failed
  data:      asset_path, thumb_path, width, height,
             source ("darkroom"|"upload"|"stub"),
             prompt (final compiled text), negative, tool_slug, model_slug, seed,
             darkroom_ref, cost, derived_from_plate_id, note
```

**Derived, never stored:** scene coverage (stub / has plates / has approved frame), board coverage (`n/17 approved`), sequence timeline.

**Storage of files:** `public/storyboard/<realm>/<song_key>/<plate_id>.<ext>` (+ `-thumb.webp`), same approach as `public/audio/breaks/`. Uploads via the same multipart pattern as `RadioBreaksController#attach_audio` (sanitize filename; write; point `asset_path`). Convert uploads/generations to WebP at a sane max (e.g. long edge 2048).

**Seed data.** Create `data/storyboard/{meantime,blind_love_atheist,entropy_and_atrophy}.yml` once from the dream-map PDFs (`pdftotext -layout` extracts them cleanly: title, theme label, intertitle, motif paragraph, tag line) and the concept bible (anchors, palette, portals, threads). A rake task `triptych:storyboard:seed` upserts 3 Boards, their Anchors, and 17 Scenes each, keyed by `(realm, song_key)`; idempotent. Validate every `song_key` against `SongKey` / the lane items (the Break system already does this for its 12 songs — reuse that check).

## 4. Services and jobs

All under `Triptych::Storyboard`, reached through the same seams the rest of the engine uses.

| Unit | Responsibility | Built on |
| --- | --- | --- |
| `PromptComposer` | Compose the final still prompt: Board `style_bible` + locked Anchor fragments for the Scene + `visual_motif` + aspect/palette hints + optional rhyme constraint. **Never include lyric text.** Returns the compiled prompt and its parts for display in the UI. | `Triptych::Prompts.builder.prompt(...).slots(...).with_controls(...)` |
| `PlateGenerator` | Create a `pending` Plate, call `Adapters::MediaGen.execute_tool(tool_slug: "image_generator", input:, model_slug:, caller_ref: {engine: "triptych", pipeline: "storyboard", plate_id:, frame_id:})`, download the returned `url`, write the file, flip to `ready`/`failed`. Supports `derived_from_plate_id` (iterate on a plate). | `Adapters::MediaGen` |
| `PlateJob` / `PlateBatchJob` | Solid Queue wrappers (same style as `TalkShortJob`). Batch uses `MediaGen.create_batch`, or N single jobs if batch results are hard to map back. | existing job infra |
| `BatchPlan` | Given a Board, list Scenes lacking an approved Frame, estimate cost, and drive **canary → batch** (one plate first; the "generate remaining" action unlocks only after the canary plate is approved). | pattern from `Production::Workflow` |
| `TimingSnapper` | Given a Scene's song, return section boundaries (and beat times when available) in ms; snap a requested start/end to the nearest one within a tolerance. | `Triptych::Section`, audio profile / beat analyzer output |
| `Projection` | Board + soundtrack → ordered list of `{scene, frame, abs_start_ms, abs_end_ms}`. Optionally reserve gaps for radio breaks via `Radio::Schedule.for(lane)` (break slots show the realm's station card). Pure function, no writes. | `Playlists::Lane`, `Radio::Schedule` |
| `RhymeLint` | Soft warnings only: another realm's Scene for the same `song_key` shares no anchor/thread; a Scene mentions a lyric line verbatim in its prompt; entropy scene prompt implies physical contact between leads; a Scene resolves (heuristic keywords). Warnings, never blockers. | simple Ruby; optional LLM pass via `Triptych::LLM` |
| `Animatic::Exporter` | Render a Scene, a lane sequence, or a Cut to MP4: per-frame holds with optional dissolve, slow push, intertitle overlay, soundtrack audio. Output `public/storyboard/exports/`. | `Triptych::FfmpegHelper`, modeled on `Cuts::Exporter` |
| `AnimaticExportJob` | Background wrapper with progress. | Solid Queue |

**Prompt-reference caveat.** The bible's method is "lock each realm's anchors first, reuse one reference still in every prompt." Whether the Darkroom image model accepts a reference image is unknown (§11). Implement `PromptComposer` so text-only anchors always work, and pass `reference_asset_path` only when the selected model's tool schema advertises an image-reference input (`MediaGen.list_tools`).

## 5. UI — four views, one mental model

Progressive disclosure is the design principle: every Scene should be usable at its *least* finished state and improve in place.

```
STUB  →  PLACEHOLDER  →  GENERATED DRAFT  →  APPROVED  →  (later) MOTION
text     uploaded/stub     plate stack         served       clip
only     image             to iterate          to player
```

### 5.1 Board — the contact sheet  `GET /trip/storyboard/:realm`

The landing page for a realm. A grid of all 17 Scenes, alphabetical, each showing its active plate (or a styleset-tinted held frame with the intertitle lettered on it when none exists).

```
┌ TRIPTYCH · STORYBOARD ─────────────  MEANTIME │ BLIND LOVE ATHEIST │ ENTROPY ─┐
│ 9/17 approved   ▓▓▓▓▓░░░░   [ANCHORS]  [GENERATE MISSING ▸ canary first]       │
│ SOUNDTRACK: lane KMTM (17)   ▸ preview sequence   ▸ shuffle 5   ▸ export       │
├──────────────────────────────────────────────────────────────────────────────────┤
│ ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐                   │
│ │ still │ │ still │ │ held  │ │ held  │ │ still │ │ held  │   9:16 thumbs      │
│ └───────┘ └───────┘ └───────┘ └───────┘ └───────┘ └───────┘   in a wrapping    │
│ A LONG AND   ABSOLUTION  ARE WE       BLIND LOVE  CONTRITION  DIMINISHING grid     │
│ DEAD END…    APPROVED    LARPING?     ATHEIST     DRAFT       RETURNS             │
│ ESCAPE       DEVOTION    THREAT       UNBELIEF    PENANCE     DEPENDENCY          │
└──────────────────────────────────────────────────────────────────────────────────┘
```

- Realm tabs swap the styleset (pure CSS swap — markup never changes).
- Per-scene chip: `STUB | DRAFT | APPROVED` as **text + brightness**, never color alone. Small marker if RhymeLint has a warning.
- Click a scene → Scene editor. Keyboard: arrows move, Enter opens.
- "Shuffle 5" opens a Sequence view (5.4) of five random scenes — the bible's stress test.
- "Generate missing" opens the `BatchPlan` sheet: count, estimate, model; runs one canary first.
- "Anchors" opens the realm's reference board (Anchor list: edit fragment, upload reference, lock).

### 5.2 Scene editor — the workbench  `GET /trip/storyboard/:realm/scenes/:song_key`

Where most work happens. Three zones plus a timeline.

```
┌ ◂ prev   ABSOLUTION   next ▸          [BOARD] [ELSEWHERE ▸]  status: DRAFT ┐
├────────────────┬──────────────────────────────────┬─────────────────────────┤
│ FRAMES         │            STAGE                 │ PROMPT & NOTES          │
│ ┌──┐ 0:00–1:12 │      ┌──────────────────┐        │ composed prompt (live)  │
│ │f1│ ● active  │      │   active plate   │        │ ▸ style bible           │
│ └──┘           │      │  “Forgiveness    │        │ ▸ anchors  ☑ ticket     │
│ ┌──┐ 1:12–end  │      │   arrived…”      │        │ ▸ motif (editable)      │
│ │f2│           │      └──────────────────┘        │ ▸ rhyme hint            │
│ └──┘           │  PLATES  [▣][▣][▣][+ upload]     │ motion note             │
│ [+ split here] │  [GENERATE ×1] [×4] [VARY ▸]     │ intertitle text + timing│
├────────────────┴──────────────────────────────────┴─────────────────────────┤
│ ▶ 0:34 ░░▒▒▓▓▓▒▒░░░▒▓▓▓▓▓▒░  waveform                                      │
│   [intro][verse][chorus ][verse][bridge][outro]   ← sections (snap targets) │
│   [   frame 1 (hold)           ][  frame 2   ]    ← draggable blocks        │
└──────────────────────────────────────────────────────────────────────────────┘
```

- **Frames rail (left):** the Scene's Frames in time order. A new Scene has exactly one Frame holding the whole song; "split here" cuts at the playhead.
- **Stage (center):** the active Plate at the Board aspect, intertitle lettered over it in the realm's display font (edit inline: click text). Under it, the Plate stack: click to set active, drag-drop or button to upload, "Generate ×1/×4", "Vary" (new Plate with `derived_from_plate_id`), "Stub" (blank placeholder with the motif as caption).
- **Prompt & notes (right):** shows the *composed* prompt split into its parts so nothing is hidden; each part is editable or toggleable (honesty principle from PRODUCT.md — never silently decide). Generate buttons are the only amber elements on the page (One Light Rule).
- **Timeline (bottom):** waveform from `Playlists::Waveform` (existing endpoint), section blocks as snap targets, Frame blocks draggable/resizable with snapping. The playhead scrubs the real audio; the Stage shows whichever Frame covers the playhead.
- **Approve:** `A` approves the selected Frame's active Plate (status → approved). Approval is explicit and reversible (retire / redraft), same transitions as `RadioBreaksController#update`.
- **Autosave:** text edits and timing changes PATCH on blur/drop. Generation is async: a `pending` Plate shows as a loading tile and fills in via Turbo Stream (or short polling if Solid Cable isn't wired for this).

### 5.3 Elsewhere — the triptych row  `GET …/scenes/:song_key?view=triptych`

This is the product's signature view and the reason the engine is called Triptych. The same song in all three realms, side by side, each at its own styleset, playhead shared.

```
┌ ABSOLUTION ───────────────────────── shared playhead ▶ 0:34 ─────────────────┐
│  MEANTIME            │  BLIND LOVE ATHEIST    │  ENTROPY AND ATROPHY          │
│  ┌────────────┐      │  ┌────────────┐        │  ┌────────────┐               │
│  │            │      │  │            │        │  │            │               │
│  └────────────┘      │  └────────────┘        │  └────────────┘               │
│  dust · kneeling     │  flood · kneeling      │  fluorescent · kneeling       │
│  elsewhere: …        │  elsewhere: …          │  elsewhere: …                 │
│  ⚠ rhyme: ticket not on left in BLA                                          │
└──────────────────────────────────────────────────────────────────────────────┘
```

Purpose: check that the three plates rhyme (same object, same side of frame, opposite state) and edit the `elsewhere` cues. Each column is a compact Scene editor (plate stack + generate). RhymeLint warnings appear under the row.

### 5.4 Sequence — the animatic  `GET /trip/storyboard/:realm/sequence`

The Projection view. Shows the soundtrack's current order as one long timeline (waveform on top, each song's frame blocks underneath, break gaps marked if enabled). Play it: stills advance with the audio. Controls: soundtrack picker (lane / song / cut), "shuffle", "export MP4". Read-only for timing — clicking a block jumps to that Scene's editor.

### 5.5 Keyboard map (keyboard-first parity is a product requirement)

`←/→` select frame · `↑/↓` prev/next scene · `Space` play/pause · `[` `]` set frame in/out at playhead · `S` split at playhead · `G` generate · `V` vary · `U` upload · `A` approve · `Esc` cancel/close · `T` edit intertitle · `E` toggle Elsewhere · `?` cheat sheet. Honor `prefers-reduced-motion`; keep an aria-live polite region for generation status.

## 6. Components, CSS and Stimulus (follow DESIGN\_SYSTEM\_REFERENCE exactly)

**Phlex views** (full-document, self-contained `css` heredoc, token-driven, `javascript_importmap_tags`) in `app/components/triptych/views/storyboard/`:

`Board`, `SceneEditor`, `Elsewhere` (triptych row; can share partial components with `SceneEditor`), `Sequence`, `Anchors`, `BatchPlanSheet`. Small shared components: `FrameThumb`, `PlateStack`, `PromptParts`, `StatusChip`, `TimelineBar`.

**Do not** add ERB, partials, a shared layout, Tailwind, a build step, or a second font pairing. Realm fonts come from the styleset's `fonts_url`; Night chrome uses Saira Stencil One + IBM Plex Mono.

**Class prefixes** (existing ones are taken: `np- tl- sc- sp- deal- slot- cyc- ss- btn- ribbon- cut- mode- past- panel- stage- studio- seam- grade- kind- role- phase-`): use `sb-` (board/layout), `fr-` (frame), `pt-` (plate), and reuse `tl-` for the soundtrack timeline (`tl-segment` for sections, new `tl-frame` for frame blocks).

**State classes:** reuse `.active .loading .error .empty .armed`; add `.stub .draft .approved .held .pending .retired .snapped`. Every one needs a visible style. Status is always **text + color/brightness together**.

**New Stimulus controllers** (`app/javascript/triptych/controllers/`, pinned in Triptych's own importmap, names `triptych--<name>`): `storyboard_board` (grid nav, realm switch), `storyboard_scene` (frame selection, autosave, keyboard map), `storyboard_timeline` (drag/resize/snap, playhead), `storyboard_plates` (upload, generate, vary, polling/stream), `storyboard_sequence`. Reuse `transport_controller` for audio.

**Audio hazard (from PRODUCT.md):** the audio element is `data-turbo-permanent`; nothing that updates frequently may be its DOM ancestor. Keep timeline/playhead state out of that subtree, and don't let Turbo Stream replacements touch the audio element.

## 7. Routes and controllers

Add inside `Triptych::Engine` routes (`lib/triptych/engine.rb`), controllers under `app/controllers/triptych/`, same style as `RadioBreaksController` (redirect-with-notice for form posts; JSON/Turbo for autosave and polling).

| Route | Controller#action | Purpose |
| --- | --- | --- |
| `GET /storyboard` | `storyboard#index` | realm picker → redirect to first Board |
| `GET /storyboard/:realm` | `storyboard#show` | Board contact sheet |
| `GET /storyboard/:realm/scenes/:song_key` | `storyboard_scenes#show` | Scene editor (`?view=triptych` for Elsewhere) |
| `PATCH /storyboard/scenes/:id` | `storyboard_scenes#update` | motif, intertitle, anchors, elsewhere, notes |
| `POST /storyboard/scenes/:id/frames` | `storyboard_frames#create` | split / add frame |
| `PATCH /storyboard/frames/:id` | `storyboard_frames#update` | timing, transition, status (`commit=approve/retire/redraft`) |
| `DELETE /storyboard/frames/:id` | `storyboard_frames#destroy` | soft delete |
| `POST /storyboard/frames/:id/plates` | `storyboard_plates#create` | upload (multipart) or stub |
| `POST /storyboard/frames/:id/plates/generate` | `storyboard_plates#generate` | enqueue `PlateJob` (`count`, `derive_from`) |
| `GET /storyboard/plates/:id` | `storyboard_plates#show` | status JSON for polling |
| `PATCH /storyboard/frames/:id/activate_plate` | `storyboard_plates#activate` | set `active_plate_id` |
| `GET /storyboard/:realm/batch_plan` | `storyboard#batch_plan` | counts + estimate |
| `POST /storyboard/:realm/batch` | `storyboard#batch` | canary / remaining |
| `GET /storyboard/:realm/sequence` | `storyboard#sequence` | Projection view |
| `POST /storyboard/:realm/export` | `storyboard#export` | enqueue `AnimaticExportJob` |
| `GET /storyboard/:realm/frames.json?song_key=` | `storyboard#frames` | **read-only player contract** (§8) |

Anchors CRUD under `/storyboard/:realm/anchors`.

## 8. Player integration (Phase S6 — contract only in v1)

The editor's v1 does not modify the radio or album players. It exposes one read-only endpoint the players can adopt later:

`GET /trip/storyboard/:realm/frames.json?song_key=absolution` → `[{ start_ms, end_ms, image_url, intertitle: {text, in_ms, out_ms}, transition_in }]` — **approved frames only**.

**Fallback chain** (so an ungenerated scene is a held frame, not a hole): approved active plate at the playhead → the Scene's first approved frame → the Board's key art (`app/assets/images/LAB/<realm>.png`) → the styleset gradient with the intertitle lettered on it.

**Mid-song realm switch:** the player keeps the playhead, asks the other realm's endpoint for the same `song_key`, and cross-fades to that realm's frame at the same time offset. This is why frame times are song-relative (D-10).

## 9. Phases and acceptance criteria

Each phase ends with host-level integration tests in the style of `radio_break_generation_test.rb` (full host triptych suite stays green).

| Phase | Scope | Done when |
| --- | --- | --- |
| **S0 Model + seed** | `Board/Anchor/Scene/Frame/Plate` STI, vocab validations, `data_attr`s, YAML seed + rake task, SongKey validation. | Seed creates 3 Boards × 17 Scenes idempotently; every `song_key` resolves; model tests pass. |
| **S1 Board + Scene editor (no generation)** | Board contact sheet, Scene editor, inline text edit, upload + stub plates, plate activation, approve/retire/redraft, realm styleset swap. | Can take a realm from all-stubs to uploaded stills approved, entirely by hand; keyboard map works; reduced-motion honored. |
| **S2 Generation** | `PromptComposer`, `PlateGenerator`, jobs, canary→batch plan, derived/vary, loading tiles. | Generate one plate for one scene end-to-end through `MediaGen` (stubbed backend in tests; one live dev smoke); canary gate blocks batch until approved. |
| **S3 Timing + timeline** | Soundtrack binding, waveform, section blocks, frame drag/resize with snapping, intertitle timing, split. | Frames time-align to sections; playhead scrubs audio and the Stage follows; times stored song-relative. |
| **S4 Elsewhere + RhymeLint** | Triptych row, shared playhead, elsewhere cues, lint warnings. | Same song visible in all three realms; lint warns on the documented cases. |
| **S5 Sequence + Animatic export** | Projection view, shuffle-5, `Animatic::Exporter`, job, download. | MP4 of one scene and of a 5-song shuffle renders with audio and intertitles; re-render replaces the file. |
| **S6 Player hook** | `frames.json` contract adopted by radio/album players with the fallback chain. | Playing a song in the radio player shows its approved frame; realm switch keeps the offset. |

S1 is the most important milestone: it delivers a working storyboard even if generation never lands.

## 10. Anti-drift rules (mirrors CHECKPOINT.md — do not violate)

- New code lives in `Triptych::Storyboard` only. No WritersRoom references. No new tables or migrations without VAMP-context sign-off.
- Generation goes through `Adapters::MediaGen`; LLM calls through `Triptych::LLM`; prompt assembly through `Triptych::Prompts`. No direct Replicate/OpenRouter calls.
- Generated or uploaded content never reaches a player until approved.
- Token names, class-selector contract and Stimulus `data-*` contract are fixed; only token values and component rule bodies vary per styleset.
- Single-user, no auth (placeholder listener), per PRODUCT.md.
- Implement from the **VAMP app root**, not the isolated engine workspace (CHECKPOINT B4 decision): Darkroom, Solid Queue and the host schema live there.

## 11. Verify first / open questions

**Verify before coding (couldn't see from the repo):**

1. Darkroom `image_generator` tool schema: accepted inputs (aspect ratio / width×height, seed, negative prompt, **reference image**), async vs sync result, result shape (tests show `{ok:, result: {"url" => …}}`), per-call cost info.
2. Which Darkroom models are free/cheap vs production tier, and whether any video tool slug exists (only needed for the later `clip` kind).
3. How the radio/album players resolve audio for an item (`Item#stream_url` under `public/`) and what the beat/section data looks like (`Triptych::Section` columns, `beat_analyzer/` output) for `TimingSnapper`.
4. `Triptych::FfmpegHelper` capabilities and whether a usable font file is available for intertitle burn-in (alternative: pre-render intertitles as transparent PNGs and overlay).
5. Whether Solid Cable/Turbo Streams are wired for the Triptych views; if not, use short polling for pending plates.

**Decisions for Scott to confirm or overrule:**

- D-5: `/trip/storyboard` as a first-class surface vs. building inside Lab.
- D-2: 9:16 default frame aspect.
- D-8: animatic-only video in v1.
- Whether radio-break gaps should appear in the Sequence view (spec'd as optional).
- Whether the other \~5 future albums (So Lo, Mean Times, 61&49…) should be supported as additional Boards from day one — the model already allows it (Board is just realm + lane), only the seed and styleset entries are missing.

## 12. Out of scope for v1

Generative video clips · multi-user / permissions · player UI changes beyond the read-only contract · lyric-driven prompting (explicitly forbidden by the bible) · auto-sequencing scenes by narrative logic (explicitly not a feature) · realm styleset redesign (use existing `Triptych::Stylesets`).

## Addendum A — Lyric timings, section cues, and lyrics as initial content

*Added 2026-12-07. This addendum **supersedes** these statements in the main spec: invariant 1.3 and the `PromptComposer` row in §4 ("never include lyric text"), the `TimingSnapper` row in §4, `Frame.snap` and the "Frame times are song-relative" assumption in D-10 (§3), and the S1/S2/S3 scopes in §9. Everything else stands.*

### A.1 What the repo shows (and what it doesn't)

| Thing | Where it lives | What I could verify |
| --- | --- | --- |
| **Audio sections** | `Triptych::Section`, one row per **Take** (MED catalog): `position, kind, label, start_time, end_time` (float **seconds**), `energy, onset_density, vocal_present, confidence, detector_version`. Written by `Analysis::SectionDetector` running `beat_analyzer/detect_sections.py`, which snaps boundaries to the beat grid and **classifies** kind (intro/verse/chorus/bridge/instrumental/outro) heuristically from energy and vocal presence. | Fully read. Kinds are a classifier's guess, not ground truth. Only a minority of takes are segmented (SUMMARY.md: 41 of 1,579 at last count). |
| **Beat / transient data** | Per-Take transient map (`transient_map_path`) from `beat_analyzer/`, with `bpm`. | Read at the producer side only. |
| **Playlist items → profiler** | `Playlists::Item` holds `audio_profile_id` + `file_path` + a `snapshot` (title, bpm, key, energy, genres, moods, `duration_sec`). The profile is `AudioProfiler::AudioProfile` with `acoustic_data` (e.g. `energy`) and `semantic_data` (artist, moods, genres). | `AudioProfiler` is **host (VAMP) code, not in this repo.** I cannot see whether it stores sections, beat grids or lyric timings, or in what shape. |
| **Lyric text** | Two stores: (1) `data/lyrics/<song_key>.md`, front-matter + `[Verse 1]`/`[Chorus]`/`[Instrumental]` headers, **no times**; (2) `Triptych::Lyrics::Document → Section → Line → Word` (`Obj` STI). `Line` has `content, syllable_count, stress_pattern, rhyme_key, bar_span, line_hash`. | Read. No time fields on lyric objects. |
| **Lyric timings** | Not found in this repo. The Darkroom `transcriber` pipeline (`MediaPipelines.transcribe_stem_to_lyrics!`) keeps **text only**. | You say the profiler produces them; that lives host-side. |

**The structural gap to resolve in the full app:** playlist items point at *profiler profiles*; sections point at *takes*. I see no join between them. If the profiler holds the broad timing data (likely, given it covers the whole catalog), the storyboard should read from the profiler and treat `Triptych::Section` as a fallback.

### A.2 Decision: one normalized, read-only timing shape behind an adapter seam

Don't let storyboard code touch `AudioProfile`, `Section` or lyric files directly. Add `Triptych::Storyboard::TimingSource` (same pattern as `Adapters::MediaGen`: default in-process backend, injectable backend for tests) returning a `SongTiming` value object:

```ruby
SongTiming
  song_key, item_id
  duration_ms, bpm
  beats_ms[], downbeats_ms[]            # may be empty
  sections[]  { ordinal, kind, label, start_ms, end_ms, confidence, lyric_section_ordinal }
  lines[]     { index, text, start_ms, end_ms, section_ordinal, confidence }
  quality     :measured | :estimated | :none   # per layer (sections, lines, beats)
  versions    { profiler:, detector:, lyrics_hash: }
```

**Source priority per layer:** profiler data → `Triptych::Section` → lyric-structure only (no times) → even split. The UI always shows the quality of what it is using (`MEASURED / ESTIMATED / NONE`) — same honesty principle as the rest of the product; never present a guess as a measurement.

**Estimating line times when only section times exist.** Use a `StructureAligner`: match the ordered lyric sections (V1, C, V2, C, Instr, V3…) to the ordered audio sections, using `vocal_present` to place instrumentals; exact 1:1 when counts match, otherwise a small order-preserving DP; mark the result `exact | inferred | unresolved`. Then distribute each lyric section's lines across its audio section in proportion to `Line#syllable_count` (or `bar_span` when present). That yields `ESTIMATED` line times from data the repo already stores. Lyric headers are the authority for section *names*; audio is the authority for section *times*.

### A.3 Refinement of D-10: anchor to structure, not raw milliseconds

`song_key` deliberately strips variant suffixes (`Suckerpunch-2` → `suckerpunch`), so different lanes may play **different renditions** of one song with different lengths and section layouts. Raw song-relative ms would then be wrong in one realm, and the Elsewhere view's shared playhead would drift. So:

- `Frame.data.snap = { to: "section"|"line"|"beat"|nil, ordinal:, edge: "start"|"end", offset_ms: }` is the **source of truth** when set; `start_ms/end_ms` are a resolved cache for the rendition the Board's lane currently plays.
- Anchor by section/line **ordinal**, never by database id (re-detection changes ids).
- Elsewhere aligns realms by **section ordinal (proportional within section)** when renditions differ, by raw ms only when durations match.
- Each Scene stores `timing_snapshot { sources, quality, versions, duration_ms, captured_at }`. If a re-profile changes the versions, show a **"timing changed — review"** banner with accept/keep; never silently move approved frames.

### A.4 Lyrics as initial content and as an optional influence

**Two separate uses — keep them separate.**

1. **Timing reference (always on, independent of any dial).** Section cues, line times, beats and energy are structural data. They shape the timeline, snapping and the animatic regardless of lyric policy.
2. **Lyric influence on prompts (a dial, default off for these three Boards).** Your reason for the rule is to stop the LLM over-weighting lyrics, and you expect to relax or reverse it, so make it a setting rather than a hard ban:

| `lyric_influence` | What `PromptComposer` receives |
| --- | --- |
| `off` (default for Meantime / Blind Love Atheist / Entropy) | nothing from the lyrics |
| `themes` | theme tags only (e.g. from `Lyrics::Document#theme_tags` / song readings), no lines |
| `lines` | the specific lyric lines that overlap the Frame's time range — this is where line timings pay off |
| `full` | the song's full lyrics plus the current section |

Set on the Board, overridable per Scene, implemented as a `PromptControls` dial through `Triptych::Prompts.with_controls`. Every Plate records `lyric_influence` and `lyric_lines_used` in its data, so you can compare outputs across settings later. **RhymeLint's "lyric text in prompt" rule fires only when the effective setting is `off`.** Reversing the bible's rule (visuals that illustrate the lyrics) then means changing the dial, not rewriting the generator; an LLM-derived "motif from these lines" helper can come later.

### A.5 Initial content before any image exists

- **"Draft from structure"** (Scene action, plus a Board-wide batch): creates draft Frames from section boundaries — one Frame per section by default, merging neighbours shorter than a minimum (e.g. 4 s) to avoid flicker, optionally grouping repeated sections. Each gets a `stub` Plate (section label + the Scene's motif as caption) and a `title_card`-style intertitle slot, so a brand-new Scene already shows a timed skeleton on the timeline.
- **Fallbacks:** if only duration is known, an even split; if nothing is known, the single full-song held Frame from the main spec.
- **Reference lyrics panel** (read-only, section-aligned, in the Scene editor's right rail): authoring aid for intertitles and motifs. Clicking a line seeks the playhead. It is reference only and is never injected into prompts unless `lyric_influence` says so.
- **Intertitle cues:** your intertitles are authored telepathic lines, not lyrics, but their *timing* naturally lands on a lyric line or section start. Offer "snap intertitle in-point to line/section start".

### A.6 Other uses of the data

- **Beat/downbeat snapping** for cuts and transitions; dissolve length as a fraction of a bar when `bpm` is known.
- **Energy suggestions** (section `energy`, `onset_density`): high energy → suggest `cut`, low → `dissolve`/`slow_push`. Suggestions only, never auto-applied.
- **Vocal presence** marks instrumental stretches — good candidates for held frames (e.g. *Distancing*, the instrumental card).

### A.7 Deltas by section of the main spec

- **§3 data model:** `Board.data` += `lyric_influence`, `timing_source_pref`. `Scene.data` += `lyric_influence` (override), `timing_snapshot`, `timing_quality`. `Frame.data.snap` as in A.3, plus optional `lyric_lines` (indices, reference only). `Plate.data` += `lyric_influence`, `lyric_lines_used`. Still no new tables.
- **§4 services:** add `TimingSource` + `SongTiming`, `StructureAligner`, `Skeleton` (draft-from-structure). `TimingSnapper` now consumes `SongTiming`. `PromptComposer` gains the lyric slot controlled by the dial. `RhymeLint` rule becomes conditional. `Animatic::Exporter` uses line/section times for intertitle in/out.
- **§5 UI:** timeline becomes up to four rows — waveform + energy curve, sections, lyric lines (toggle `L`), beat ticks when zoomed (snap toggle `B`). Add a quality badge, the Lyrics rail tab, the influence control shown inside the prompt parts (always labelled with its current value), the "timing changed" banner, and a **Draft from structure** button on empty Scenes. Keyboard additions: `L`, `B`.
- **§9 phases:** **S1** gains `TimingSource` (sections + duration only, with fallbacks) and *Draft from structure*, so the hand-built workflow starts from a timed skeleton. **S2** gains the `lyric_influence` dial and provenance on Plates. **S3** gains the lyric-line lane, line/beat snapping, `StructureAligner`, and the timing-snapshot/"changed" flow. Acceptance: a Scene with sections but no lyric times shows `ESTIMATED` lines; a re-profile never moves approved frames without an accept.

### A.8 Discovery checklist for the full-app (VAMP) context

Answer these before implementing `TimingSource`; most of the rest of the addendum depends on them.

1. Where does the profiler store **sections, beat/downbeat grids and lyric timings**? Model/table/column names, JSON keys inside `acoustic_data`/`semantic_data` or separate tables, **units (seconds vs ms)**, and any versioning/fingerprint.
2. How are **lyric timings produced** (forced alignment, STT with word timestamps, manual) and at what granularity (word/line/section), with what confidence? What is the join key to `Lyrics::Document` lines — index, text, or `Lyrics::Line#line_hash`?
3. Is there a join from `Playlists::Item` (`audio_profile_id`) to `Triptych::Take`/`Section`, or are they disjoint populations? For the 17 songs in the three lanes, which source actually has data?
4. For each `song_key`, do the three lanes use **different renditions** (different durations or structures)? This decides how much the Elsewhere alignment in A.3 matters.
5. Section **labels**: are the profiler's labels better than the energy-heuristic `kind`? Prefer whichever matches the lyric headers more often.
6. Is the beat grid in the profiler or only in per-take transient maps?

If the answers show the profiler already exposes normalized sections and line times, `TimingSource` is a thin adapter and `StructureAligner` becomes a fallback rather than the main path.
