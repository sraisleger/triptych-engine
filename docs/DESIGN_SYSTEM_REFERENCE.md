# Triptych Front-End Design System — Styleset Authoring Reference

> **Purpose.** This document describes how front-end styling works in the
> triptych-engine so that an external model (e.g. a vision-capable LLM) can
> produce a new **styleset** from reference images that integrates with minimal
> disruption. Hand this file to the model together with your images, ask for the
> deliverable described in §10, and paste the result back for integration.
>
> Canonical sources: `docs/DESIGN.md` (world contract for the current set,
> "The Night Cyclorama"), `app/assets/stylesheets/triptych/base.css` (canonical
> token sheet), `app/components/triptych/**` (all styled markup + per-view CSS).

---

## 1. Architecture at a glance

- **Framework:** Rails engine. All Triptych pages are **Phlex components**
  (`Phlex::HTML` via `Triptych::ApplicationComponent`). There is **no ERB, no
  partials, no Tailwind/build step** for Triptych pages. (A separate
  `writers_room` sub-app exists — out of scope; do not style it.)
- **Page model:** Every top-level view renders a **complete HTML document**
  (`doctype → html → head → body`). There is no shared layout for Triptych
  views — each page is self-contained.
- **CSS model:** Every page-level view defines a private `css` method returning
  a `<<~CSS` heredoc, injected into `<head>` via
  `style { raw(Phlex::SGML::SafeValue.new(css)) }`. There is **no external
  stylesheet link** for Triptych pages. `base.css` exists in the asset pipeline
  as the canonical token reference but views carry their own copy of the tokens.
- **JS:** Stimulus controllers under `app/javascript/triptych/controllers/`,
  loaded via `javascript_importmap_tags`. All hooks are `data-*` attributes.
- **Fonts:** Google Fonts via `<link>` in `render_head` — currently
  `Saira Stencil One` (display) + `IBM Plex Mono` (data).

## 2. Anatomy of a styled view (the contract every page follows)

```ruby
module Triptych
  module Views
    class Example < Triptych::ApplicationComponent
      def initialize(session:, take:) ... end

      def view_template
        doctype
        html do
          head { render_head }
          body { render_body }
        end
      end

      private

      def render_head
        title { "Triptych …" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        csrf_meta_tags
        csp_meta_tag
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "<GOOGLE FONTS URL>")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
        javascript_importmap_tags
      end

      def render_body
        div(class: "example", "data-controller": "triptych--transport") do
          # … sections …
        end
      end

      def css
        <<~CSS
          :root { /* design tokens — see §3 */ }
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { /* font, background, color */ }
          /* component rules */
        CSS
      end
    end
  end
end
```

Two CSS idioms coexist in the codebase; **new work should be token-driven**:

- **Token-driven** (canonical): `stage.rb`, `style_studio.rb` — full `:root`
  token block, all rules reference `var(--*)`.
- **Literal-hex** (legacy/lightweight): `readings.rb`, `ops/*` — hardcodes the
  same palette values. Acceptable for ops pages; do not extend the pattern.

## 3. Design tokens — the integration surface

The `:root` token block is the primary swap point for a new styleset. **Keep
the token names identical; only change values.** Every existing component
references these names, so a token-swap alone re-skins the entire app.

```css
:root {
  /* Ground */
  --cyc-black: #04040a;            /* base surface / fallback */
  --cyc-black-2: #060714;          /* secondary surface */

  /* Palette ramp A — "structure" (was cobalt) */
  --cobalt-deep: #101a3c;
  --cobalt: #2a3a6f;
  --cobalt-light: #3d5290;

  /* Palette ramp B — "atmosphere" (was rose) */
  --rose-deep: #33204a;
  --rose: #5b2c46;
  --rose-light: #e08aa5;

  /* Action + illumination */
  --amber: #ffb45e;                /* THE action color — armed/next/active only */
  --amber-dim: #8a6233;
  --cyc-white: #e8f4ff;            /* primary text / full illumination */
  --cyc-white-dim: rgba(232, 244, 255, 0.12); /* hairlines, dim text (0.12–0.42 in use) */

  /* Phase gradients (bottom→top, dark→light) — see §4 */
  --cyc-night:    linear-gradient(to top, #04040a 0%, #060714 100%);
  --cyc-first:    linear-gradient(to top, #060714 0%, #101a3c 100%);
  --cyc-dawn:     linear-gradient(to top, #101a3c 0%, #33204a 50%, #5b2c46 100%);
  --cyc-day:      linear-gradient(to top, #5b2c46 0%, #e08aa5 50%, #e8e4d8 100%);
  --cyc-blackout: linear-gradient(to top, #04040a 0%, #04040a 100%);

  /* Typography */
  --font-display: 'Saira Stencil One', Impact, sans-serif;
  --font-mono: 'IBM Plex Mono', ui-monospace, 'SF Mono', monospace;

  /* Type scale */
  --text-display: clamp(1.75rem, 5vw, 2.125rem);
  --text-cue: 0.75rem;
  --text-data: 0.6875rem;
  --text-micro: 0.625rem;

  /* Spacing scale */
  --cyc-space-xs: 4px;  --cyc-space-sm: 8px;  --cyc-space-md: 16px;
  --cyc-space-lg: 24px; --cyc-space-xl: 40px;

  /* Motion */
  --cyc-ease: cubic-bezier(0.4, 0, 0.2, 1);
  --cyc-duration: 600ms;
  --cyc-duration-fast: 200ms;
}
```

### Semantic roles (what each token *means*, independent of hue)

| Token(s) | Role |
|---|---|
| `--cyc-black*` | Deepest ground; what the surface always returns to |
| `--cobalt-*` | Structure ramp: horizon band, cue rail, timeline track, links |
| `--rose-*` | Atmosphere ramp: warmth above the horizon, ambient glow |
| `--amber` | **The only color that acts** — armed seam, next cue, active Deal slot, hover targets. Rarity is the point; do not use it decoratively |
| `--cyc-white` | Full illumination — primary text, progress fill, climax text |
| `--cyc-white-dim` | Hairlines, secondary text, track lines |
| `--font-display` | Titles + cue names only (stencil voice) |
| `--font-mono` | **Everything else** — data, labels, UI chrome (tabular voice) |

## 4. Phase light-state system

The session phase drives the page background. This is **structural**, not
decorative — a new styleset must define all five gradients and all five
per-phase color/name pairs.

**Container classes** (on `.stage`, `.triptych`, or `body` — set by Ruby at
render and updated live by `beacon_controller.js`):

```css
.stage.phase-opening    { background: var(--cyc-night); }
.stage.phase-rising     { background: var(--cyc-first); }
.stage.phase-midpoint   { background: var(--cyc-dawn); }
.stage.phase-climax     { background: var(--cyc-day); color: #1a1a2e; } /* ink flips at day */
.stage.phase-resolution { background: var(--cyc-blackout); }
```

Phase sequence: `opening → rising → midpoint → climax → resolution`
(i.e. night → first light → dawn → day → blackout).

**Phase indicator classes** (on `.now-phase`, set by `Triptych::Panel::Now`):
`phase-opening | phase-rising_action | phase-midpoint | phase-climax |
phase-resolution`. Each defines `--phase-color` and `--phase-name` custom
properties consumed via:

```css
.now-phase { color: var(--phase-color, var(--cyc-white-dim)); }
.now-phase::before { content: var(--phase-name, "") " "; }
```

Phase labels must be text + color together — never color alone.

`@media (prefers-reduced-motion: reduce)` must freeze transitions/animations;
the light state itself stays.

## 5. Typography contract

- **Two voices only:** `--font-display` for titles and named cues (uppercase,
  letter-spacing ~0.24em), `--font-mono` for everything else. No third face.
- **Hierarchy:**

| Level | Font | Size | Notes |
|---|---|---|---|
| Display | display | `--text-display` | 1.1 line-height, 0.24em tracking, uppercase |
| Cue label | display or mono | `--text-cue` | 0.2em tracking, uppercase |
| Data | mono | `--text-data` | `font-variant-numeric: tabular-nums` always |
| Micro | mono 600 | `--text-micro` | 0.14em tracking, uppercase — role/status labels |

- No long-form prose; text is either a cue name or a data readout.
- A new styleset may change **which** two fonts load (update the Google Fonts
  `<link>` + `--font-display`/`--font-mono` together) but must keep the
  display-vs-data division and tabular numerals.

## 6. Form-language rules (current world — replaceable, but state your own)

The current "Night Cyclorama" set's named rules (from `DESIGN.md`). A new
styleset **may break these** — they describe the current world, not the
machinery — but the replacement must articulate equivalents:

- **Light-Only depth:** no `box-shadow`, no `border`, no `outline` on surface
  elements; depth is brightness. (Exception: media-frame hairline.)
- **No-Rectangle:** no cards/panels/rectangle buttons; circles, lines, text only.
- **Drenched surface:** gradient carries 60–80% of the view; content lettered on.
- **One Light Rule:** `--amber` (or its replacement) reserved for action states.
- **Phase-Honesty:** background tracks real session phase.

JS-visible behavior that any world must preserve: hover states exist on all
interactive elements; focus/active communicate via color/glow; `prefers-reduced-motion` honored.

## 7. Component + class inventory (the selectors a styleset must cover)

Naming convention: terse prefixed classes. Prefixes in use:
`np-` (now playing), `tl-` (timeline), `sc-`/`sp-` (seam card/panel),
`deal-`/`slot-` (Deal houselights), `cyc-` (spread cards), `ss-` (style
studio/mixer), `btn-`, `ribbon-`/`cut-`, `mode-`, `past-`, `panel-`,
`stage-`, `studio-`, `seam-`/`grade-`, `kind-`, `role-`, `phase-`.

| File (`app/components/triptych/`) | Surface |
|---|---|
| `views/stage.rb` | Main listener page — nav, now-playing, transport, cue rail, panels, Deal houselights, seams list, cut ribbon. The fullest styleset target. |
| `views/style_studio.rb` | Style/song switching studio — style-btn list, dropdown, transport, timeline |
| `views/spreads/show.rb` + `spreads/card_plate.rb`, `facedown_card.rb`, `spread_sheet.rb` | Spread draw — facedown circles, card plates |
| `views/album_stage.rb`, `album_maker.rb`, `albums_index.rb` | Album playback/making — variant plates, track timeline |
| `views/catalog.rb`, `cuts_index.rb`, `cuts_show.rb`, `readings.rb`, `suno.rb`, `suno_playlists.rb` | Index/listing pages — topbar nav, tables/lists |
| `views/mixer_drawer.rb`, `mode_switch.rb`, `cut_ribbon.rb`, `section_timeline.rb` | Sub-components rendered inside stage |
| `panel/deal.rb`, `deal_slot.rb`, `now.rb`, `past.rb` | Stage panels |
| `ops/seams_index.rb`, `seams_show.rb`, `takes_index.rb`, `takes_show.rb` | Ops/admin pages — tables, status chips, filters |

Recurring structures to restyle: `.topbar`/`.stage-topnav` (fixed brand + nav
links), `.transport` (text buttons + `.time-display`), `.progress-bar`
(1px track + fill), `.timeline-track`/`.tl-segment` (cue rail),
`.deal-slots`/`.deal-slot` (circular radial-gradient houselights),
`.seam-card` (border-left accent), `.style-btn`, `.mode-btn`, `.cut-chip`,
`.takes-table`, `.filters`.

## 8. The Stimulus contract — DO NOT TOUCH

Styling hooks are `data-*` attributes wired to Stimulus. A styleset changes
**visuals only** — never attribute names, class names, or element semantics.

- **Controllers:** `data-controller="triptych--<name>"` where name ∈
  `transport, beacon, stage, slot, spread, mode, timeline, mixer,
  album_player, style_studio, ribbon`
- **Actions:** `data-action="click->triptych--<name>#<method>"`
- **Targets:** `data-triptych--<name>-target="<camelName>"`
- **Values:** `data-triptych--<name>-<prop>-value="…"`

**JS-toggled state classes** (must have styles or the UI breaks silently):

- `.active` — tl-segment, mode-btn, style-btn, slot-audition, sc-audition,
  ss-mute/ss-solo, variant plates, nav links
- `.playing` — btn-play
- `.selected` / `.dimmed` — triptych-facedown cards
- `.keyboard-selected` — deal-slot
- `.empty` — deal-slot
- `.updating` — panel-now
- `.switching` — np-title
- `.loading` / `.error` — style-btn, variant plates
- `.armed` → `.tl-armed` marker on cue rail (amber pulse animation)

**Variant classes set by Ruby:** `phase-*` (§4), `kind-*` (intro, verse,
chorus, bridge, instrumental, outro — section/section-kind chips),
`grade-*` (excellent, good, usable, risky — seam badges + border accents),
`role-*` (deepen, shift, change, wild — deal-slot glows), `rev`/`reversed`
(tarot cards).

## 9. What is fixed vs. what is free

**Fixed (integration contract):**
- All class selectors, `data-*` attributes, element structure
- All token names in `:root` and the five phase gradient slots
- Display/data font duality, tabular numerals, the type-scale token names
- State classes above must receive visible styles
- `* { margin:0; padding:0; box-sizing:border-box; }` reset convention

**Free (the styleset):**
- Every token *value* (palette, gradients, fonts, spacing, motion)
- Which two fonts load (update link + both font tokens together)
- Component-level rule bodies — add/override properties freely
- The world metaphor itself (the current cyclorama is one set, not the system)

## 10. Deliverable format for a new styleset

Ask the external model to return, in this order:

1. **Set header** — name, one-line thesis, 3–5 named rules of the new world
   (replacing §6's), source-image palette rationale.
2. **Fonts** — Google Fonts `<link>` URL(s), and which family maps to
   `--font-display` vs `--font-mono`.
3. **`:root` block** — complete replacement using the exact token names in §3,
   including all five `--cyc-*` phase gradients retargeted to the new world
   (they remain "darkest → brightest" phase states; rename the *mood*, keep
   the slots).
4. **Phase table** — for each of the 5 phases: gradient token assignment,
   text color (note: climax may need dark ink like `#1a1a2e`), `--phase-color`,
   `--phase-name` string.
5. **Component CSS** — a single `<<~CSS`-ready block keyed to the §7 selector
   inventory, covering every state class in §8. Written as overrides against
   the current component rules (I will merge per-view).
6. **Role mapping** — which new color takes over the `--amber` action role
   and why it stays rare.

Rules for the output: plain CSS only (no Sass, no variables beyond the §3
set + per-component locals like `--phase-color`), hex/rgba values, no
`!important` except matching the existing `text-*` utility classes, keep
`prefers-reduced-motion` handling.

## 11. Integration notes (for me, on return)

- Token swap lands identically in each view's `css` heredoc `:root` block and
  in `app/assets/stylesheets/triptych/base.css`.
- Per-view component overrides paste into that view's `css` heredoc under its
  section comments (e.g. `/* ── Deal — houselights … */`).
- New fonts: swap the Google Fonts `href` in each view's `render_head`.
- `docs/DESIGN.md` gets a sibling doc for the new world; do not overwrite.
