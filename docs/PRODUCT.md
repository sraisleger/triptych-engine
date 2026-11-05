# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

One: Scott — owner-operator. Triptych is a personal listening and live-remix instrument over his own catalog (~2,576 Suno-derived clips: songs, covers, stems, mashups, remixes, synced from the MED media hub). Single-user by design for this phase: the listener is a placeholder (no auth), and multi-user concerns are out of scope. Confirmed 2026-09-01.

## Product Purpose

Triptych is a server-authoritative compositional media player. It deconstructs songs into sections and stems, then reassembles them live: during a listening session the listener splices between renditions ("takes") at section boundaries, and — because renditions share a section grid — hears one continuous song. The listening session itself is the output: every committed splice is recorded as a **Cut**, a durable edit decision list that can be re-rendered to a real audio file.

A tarot **Spread** drawn each day constrains which works enter rotation; the **Deal** presents four role-based candidates (Deepen / Shift / Change / Wild) recomputed as the session progresses.

Dual-mode architecture (confirmed 2026-09-01 — the target for this UI phase, not yet built): Triptych is two experiences joined by a designed transition. A **control surface** owns the music selection process and settings — spread draw, trackset, modes, mixer, session setup. A separate **listener experience** is the entertainment surface while the playlist plays: curated media (art, plates, video, visual material) sequenced and transitioned by the session's own structure — the audio cues and correlates the visuals. Splicing stays available during listening as subtle, keyboard-first gestures with minimal visual affordances; the visuals stay dominant. The transition between control and listening is itself a designed moment.

Success for the current UI phase (confirmed 2026-09-01, in priority order): 1) the daily ritual — spread draw → session → splice → cut — flows without friction, keyboard-first; 2) a visually distinctive, portfolio-grade identity the audio deserves; 3) operational clarity — always know what is playing, what changed, and what the system is doing.

## Positioning

The mechanism no neighboring product truthfully has: section-grid-aligned live recombination — any two renditions sharing a computed section grid can be swapped at a boundary and heard as one continuous song — with the whole session captured as a durable, re-renderable Cut rather than an ephemeral live experience. The tarot spread is a real selection constraint system, not thematic decoration.

## Operating Context

Daily ritual, one session at a time, across two surfaces. In the control surface: draw the Spread and set up the session (trackset, mode, mixer). A designed transition opens the listener experience, where the playlist plays and curated media is sequenced by the session's structure — sections, seams, and phases cue the visuals. While listening, audition and commit splices as subtle keyboard gestures (keys 1–4; ←/→ select, Enter commit, Esc cancel, Space play/pause, ↑/↓ section nav; hover/long-press for ducked auditions); seams commit at the next section boundary and hold vs. bail is recorded as implicit feedback → finalize → the Cut exports to audio.

Runs as a Rails engine mounted at `/trip` inside the VAMP host app (Rails 8.1, Phlex 2 + Hotwire + Stimulus, importmap, hls.js) backed by the STUDIO ecosystem: MED (SQLite catalog + librosa analysis sidecar) for media and metadata, server-side ffmpeg for segment and bridge rendering, HLS for delivery. Domain vocabulary is durable product terminology: Spread, Deal, slot role, take, seam, splice, bridge, Cut, ribbon.

## Capabilities and Constraints

Confirmed as of 2026-09-01:

- The dual-mode architecture — control surface + listener experience + designed transition, curated-media visual layer, in-listen gesture splicing — is the confirmed product target for this phase. The incumbent single-Stage implementation predates it and is due for replacement; the spec'd §10.1 layout no longer binds composition.
- Spec §10 component tree is implemented: Stage with AudioTransport (a `data-turbo-permanent` `<audio>` — nothing that updates frequently may be its DOM ancestor), Panels Past/Now/Deal, SectionTimeline, Transport, ModeSwitch, MixerDrawer, CutRibbon, SpreadSheet, FeedbackBar, LiveRegion. 20 Phlex components, 9 `triptych--*` Stimulus controllers.
- Streaming: HLS via CDN-pinned hls.js (vendoring pending, punchlist P2-3); native HLS on Safari; range-request segment serving.
- The server owns audio: ffmpeg renders segments and bridges (crossfade / hard cut / tempo bridge); the client's only state channel is the beacon (playhead POST every 10s and on section change).
- Masters mode only — split_track/multitrack segment rendering not yet implemented (P2-4); the HLS playlist does not update after a splice (P1-3). These bound what the UI can honestly present today.
- Legacy WritersRoom UI (views, `wr_*` Stimulus controllers, importmap pins) remains in the tree pending removal (P2-1) — the engine's front end currently carries two eras of code.
- 17 punchlist items blocked on user decisions or external dependencies (`docs/PUNCHLIST.md`); 26 unit tests pass at the lib level, none for controllers/views.
- Placeholder listener (OpenStruct) — intentional while single-user.

## Brand Commitments

- **Visual world: The Night Cyclorama** (confirmed 2026-09-02). The session is staged as theater light: a cyclorama gradient passes from black night through cobalt and rose into white day as the session's phase climbs. Every section boundary is a named lighting cue. The Deal is four houselights. The Cut is a running order. No cards, no panels, no chrome — light and lettering only. Stencil caps (Saira Stencil One) for display and cue names; tabular mono (IBM Plex Mono) for all data. Amber is the only active color. `DESIGN.md` records the full system. The incumbent spec §10.3 visual direction (dark neutral field, semantic-only color, typographic tarot plates) is superseded.
- The name (Triptych, mounted at `/trip`) and the tarot/domain vocabulary remain binding.

## Evidence on Hand

- `docs/TRIPTYCH_WR_SPEC.md` v0.2.0 — full spec: component tree (§10), Turbo/Stimulus surface (§11), visual direction (§10.3), answered design questions (§16), open questions (§17).
- `docs/TRIPTYCH_BUILD_SUMMARY.md` — 8-phase build retrospective including context for this UI phase.
- `docs/TRIPTYCH_POSTBUILD_ANALYSIS.md` and `docs/PUNCHLIST.md` — current state and blocked items.
- `docs/handoff.md` (2026-09-01) — MED integration and streaming-path truth.
- MED catalog: ~2,576 entries with titles, lineage, BPM, and transient maps; real audio on tiered storage.
- Incumbent UI is functional but prototype-grade: `app/assets/stylesheets/triptych/base.css` is 76 lines (zinc neutrals + five phase colors) over the full component tree.
- Absences future work must not fabricate: no other users, testimonials, metrics, or marketing claims; cover-art/artwork assets not established in-repo.

## Product Principles

1. **The session is the product.** Every surface serves listen → audition → splice → Cut; the Cut ribbon is visible from the first second so "something is being made" is never in doubt.
2. **Ritual flow first.** Friction between spread draw and finalized Cut is the primary enemy; keyboard-first is the default interaction, pointer the alternative.
3. **The audio directs the visuals; the interface stays out of the way.** In the listener experience, curated visual material is sequenced by the session's own structure — sections, seams, phases — never an unrelated slideshow, and controls recede to keyboard-first gestures; at most four decisions surface at once; silence in the interface is a feature.
4. **Honesty over polish.** Surface system state truthfully — predicted vs. heard seam grades, "applies at next boundary" latency, empty-but-labelled slots; never fake capability the backend lacks (stem modes today).
5. **Tarot is an algorithm, not a skin.** Render the divination layer as a considered typographic system, because it is the actual selection mechanism.

## Accessibility & Inclusion

Keyboard-first parity is a product requirement, not a fallback — the full keyboard map is the primary interaction. `prefers-reduced-motion` and an aria-live polite region are already in the component tree and must survive any redesign. Formal WCAG target: undecided.
