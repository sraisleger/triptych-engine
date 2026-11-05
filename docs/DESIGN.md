<!--
DIRECTION CONTRACT — The Night Cyclorama
THESIS: The session is a lighting cue. The cyclorama's light state IS the surface — not a skin over a player but the room itself, passing from night through dawn to day as the session's phase climbs. Refuses the category-default dark dashboard with accent-colored widgets.
OWN-WORLD: Depthless cyc black ground, cobalt horizon band, rose gathering above, white-day wash for climax. Stencil caps for cue names, tabular mono for timing. Horizontal horizon bands stacked dark to light. Houselamps for the Deal. A scrubbable cue timeline. No boxes, no cards, no chrome — light and lettering only.
STORY: The visitor enters a dark room. A low cobalt band appears — the spread is drawn. As the session builds, rose gathers, the cyclorama brightens. Section boundaries are named cues. The Deal glows as four houselights. The Cut is a running order. At climax, the room is full day. Then blackout, and the next session's night begins.
FIRST VIEWPORT: Near-black ground, a low cobalt horizon band at the lower third, the playing work's title in stencil caps centered above it, a thin cue rail with the next cue in amber, four dim houselights low — one armed. The Cut running order as a single mono line at the floor.
FORM: Challenger "stagecraft-theater-lighting-cyclorama-dawn" from roll key e0f8d3d3, position 3 of 7 on the derived list. Staging: collective-fields-condensed-outtakes (takes-as-variants condense to the keeper). Seed key: e0f8d3d3.
-->

<!-- SEED: established with the user before implementation; re-run /impeccable document once there's code to capture the actual tokens and components. -->
---
name: Triptych
description: A compositional media player staged as theater light — the session is a lighting cue, the cyclorama is the room.
---

# Design System: Triptych

## Overview

**Creative North Star: "The Night Cyclorama"**

Triptych is a dark room lit by its own content. The cyclorama — the curved back wall of a theater stage — is the entire surface: a depthless black ground that passes through cobalt, rose, and white-day as the listening session's phase climbs. No player dashboard, no card grid, no chrome. The room IS the light state, and the light state IS the session's structure.

The world comes from theater lighting design: lighting plots, cue sheets, cyclorama dawn sequences. Every section boundary in the audio is a named lighting cue. The Deal's four candidates are houselights — dim circles that brighten when armed. The Cut is a running order, a stage manager's cue sheet. The transition between control and listening is itself a lighting cue — the designed moment where the control surface dims and the cyclorama rises.

The surface is drenched in its color strategy: the cyclorama gradient is not a background but the primary visual material, carrying 60-80% of what the visitor sees. Content — media, titles, data — is lettered onto the light, not placed in containers. Stencil caps and tabular mono are the only typographic voices, because lighting plots use them and nothing else.

**Key Characteristics:**
- The cyclorama gradient IS the surface — phase-driven, never decorative
- Stencil caps for all display and cue naming; tabular mono for all data
- Horizontal horizon bands, never cards or boxes
- Light is the only depth cue — no shadows, no borders, no elevation
- Named cues are the navigation grammar
- Houselamps are the Deal — four circles, one armed amber
- The transition is a lighting cue, not a page navigation
- `prefers-reduced-motion` freezes the cyclorama at its current phase

## Colors

The cyclorama is a five-phase light state, not a static palette. Each phase is a gradient from the depthless black ground upward through the session's structural color. Color is never the sole signal — every phase carries a text label and a pattern.

### Phase Light States

- **Night / Opening** (`#04040a → #060714`): Depthless cyc black. The control surface. The spread is drawn in near-darkness; a low cobalt band is the only light.
- **First Light / Rising Action** (`#060714 → #101a3c`): A low cobalt horizon band appears and deepens. The session has begun; the trackset is established.
- **Rose Dawn / Midpoint** (`#101a3c → #33204a → #5b2c46`): Cobalt at the horizon, rose gathering above it. The listener experience at full expression; media is lit by warm dawn light.
- **White Day / Climax** (`#5b2c46 → #e8e4d8`): The fully active state. The cyclorama approaches full illumination. Reserved for the session's peak — not every session reaches it.
- **Blackout / Resolution** (`#04040a`): Return to night. The Cut is finalized; the next session's night begins.

### Signal Colors

- **Cobalt** (`#101a3c` to `#2a3a6f`): Structure — the horizon band, the cue rail, the timeline track.
- **Rose** (`#5b2c46` to `#e08aa5`): Atmosphere — the gathering warmth above the horizon, the media frame's ambient glow.
- **Amber** (`#ffb45e`): The worklight — armed splices, the next-cue indicator, the active houselamp. The only color that acts.
- **Cyc White** (`#e8f4ff`): Full illumination — the progress fill, the climax state's text color, the media frame border at day.
- **Cyc Black** (`#04040a`): The ground — always the base, always the fallback, always what the surface returns to.

### Named Rules

**The One Light Rule.** Amber is the only color that acts. Cobalt and rose are atmosphere; white is illumination; amber is the worklight — it appears only on armed splices, the next cue, and the active Deal slot. Its rarity is the point.

**The Drenched Rule.** The cyclorama gradient carries 60-80% of the surface. Content is lettered onto light, never placed in opaque containers. If a region has no gradient, it is not part of the surface.

**The Phase-Honesty Rule.** The light state tracks the session's actual phase, never a decorative mood. A session at midpoint shows rose dawn because it IS at midpoint, not because rose looks good. Blackout is a real state, not a transition effect.

## Typography

**Display / Cue Font:** Saira Stencil One (with fallback: Impact, sans-serif)
**Data / Label Font:** IBM Plex Mono (with fallback: ui-monospace, monospace)

**Character:** Lighting-plot notation — stenciled all-caps for cue names and titles, tabular monospace for timing data and system state. Two voices, no body face. The world has no long-form prose; every text element is either a cue name or a data readout.

### Hierarchy

- **Display** (400, clamp(1.75rem, 5vw, 2.125rem), 1.1, letter-spacing 0.24em, uppercase): The playing work's title, centered above the horizon. The only text that uses the stencil face at scale.
- **Cue Label** (400, 0.75rem, 1.4, letter-spacing 0.2em, uppercase): Named cues on the timeline, phase tags, section labels. Stencil face at data scale.
- **Data** (400, 0.6875rem, 1.5, tabular-nums): BPM, duration, energy, timestamps, seam scores. IBM Plex Mono. Always tabular, always monospace.
- **Micro Label** (600, 0.625rem, letter-spacing 0.14em, uppercase): Role labels (DEEPEN / SHIFT / CHANGE / WILD), status badges, constraint tags. IBM Plex Mono at the smallest scale.

### Named Rules

**The Two Voice Rule.** Saira Stencil One for display and cue names. IBM Plex Mono for everything else. No third face, no body serif, no exception. If text is not a cue name, it is data.

**The No-Body Rule.** The surface has no long-form prose. Settings are labels and values, not paragraphs. If a description exceeds one line, it is a cue annotation, and it uses the data face at cue-label size.

## Layout

The surface is organized as horizontal horizon bands stacked from dark (bottom) to light (top), mirroring a cyclorama's physical light distribution. The gradient IS the layout — the visitor's eye reads bottom-to-top because that is where the light gathers.

### Control Surface (night state)
- Full-viewport near-black gradient
- Spread draw centered, four facedown cards in a horizontal row
- Settings as label-value pairs in mono, arranged in a single column at the left margin
- No panels, no drawers, no modals — everything is on the cyclorama

### Listener Experience (dawn through day)
- Full-viewport phase gradient
- Media frame centered, letterboxed, lit by the current phase
- Title in stencil caps centered above the media frame
- Cue rail: a thin horizontal line below the media frame with named cue ticks
- Houselights: four circles in a horizontal row at the lower third — the Deal
- Running order: a single mono line at the floor — the Cut

### Responsive
- Small screens stack the horizon bands vertically (the cyclorama narrows but does not flatten)
- The cue rail and houselights remain horizontal — they are the primary interaction surface
- The media frame scales with viewport width; the horizon band height is fixed at one-third of the viewport

### Spacing
- [to be resolved during implementation]

## Elevation & Depth

**No shadows. No borders. No boxes.** Depth is conveyed by light alone: the cyclorama gradient creates atmospheric depth, the houselights' radial glow creates focal depth, the media frame's ambient halo creates object depth. A shadow on this surface would be a shadow on light — a contradiction.

### Named Rules

**The Light-Only Rule.** Depth is light. A brighter element is closer; a dimmer element is further. No `box-shadow`, no `border`, no `outline` on any surface element. Focus states brighten the element's glow, they do not ring it.

**The Media Frame Rule.** The media frame is the only element with a border, and its border is a 1px hairline in cyc white at low opacity — the proscenium arch. Everything else is unbounded.

## Shapes

The form language is circular and linear, never rectangular. Houselights are circles. The cue rail is a line. The progress fill is a line. The media frame is the only rectangle, and it is letterboxed (16:9 or the media's native aspect). Buttons are text with a glow, not rectangles with backgrounds. Inputs are underlines, not boxes.

### Named Rules

**The No-Rectangle Rule.** No cards, no panels, no buttons-as-rectangles, no input boxes. The only rectangle is the media frame. Everything else is a circle, a line, or text.

## Components

[No components exist yet. Components will be documented after the first build establishes them.]

## Do's and Don'ts

### Do:
- **Do** let the cyclorama gradient carry the surface — it is the primary visual material, not a background.
- **Do** use amber exclusively for armed splices, the next cue, and the active Deal slot.
- **Do** label every phase state in text alongside its color — color is never the sole signal.
- **Do** freeze the cyclorama at its current phase under `prefers-reduced-motion`; the light state stays, the animation stops.
- **Do** use the cue rail as the primary navigation surface — it is scrubbable, keyboard-operable, and screen-reader-announced.
- **Do** treat the transition between control and listener as a lighting cue — a designed moment, not a route change.

### Don't:
- **Don't** add cards, panels, drawers, modals, or any opaque container — content is lettered onto light.
- **Don't** use shadows, borders, or outlines on any element except the media frame's proscenium hairline.
- **Don't** introduce a third font face — stencil caps and tabular mono are the only typographic voices.
- **Don't** show a phase the session hasn't reached — the light state tracks truth, not mood.
- **Don't** place the Deal in a sidebar or grid — it is four houselights in a horizontal row at the lower third.
- **Don't** use violet, zinc, or the incumbent's palette — the cyclorama is cobalt, rose, amber, and cyc white on black.
- **Don't** fake the cyclorama with a static gradient — it is a living light state that responds to the session's phase, section position, and energy.
