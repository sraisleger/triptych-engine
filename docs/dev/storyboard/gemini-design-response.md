Here are the three stylesets derived directly from the visual language, color palettes, and tarot mechanics of the generated artwork, built strictly against the `triptych-engine` §10 deliverable contract.

---

# Styleset 1: Meantime ("The Sun-Bleached Canyon")

### 1. Set Header

* **Name:** The Sun-Bleached Canyon (`meantime`)
* **One-line thesis:** A parched, sepia-and-ochre spaghetti-western expanse where time dries out in the canyon air and action sparks like flint against dry timber.
* **Named Rules:**
1. **Sun-Scorched Parchment:** Surfaces carry the warm, dusty grain of aged film stock and desert canyon rock (`#140d09` to `#e8c391`), rejecting digital coldness.
2. **Etched Borderlines:** Unlike the Night Cyclorama's borderless light, elements use 1px sun-faded ink hairlines (`rgba(244, 232, 209, 0.16)`) and fine double-rules reminiscent of tarot card frames and vintage playbills.
3. **Campfire Spark Rule:** `--amber` is mapped to glowing campfire ember (`#ff6b2b`), strictly reserved for armed cues, active selections, and transport triggers.
4. **Mirage Depth:** Tarot spreads and Deal slots float like sun-baked clay medallions and worn cardstock over the canyon horizon.


* **Source-Image Palette Rationale:** Extracted from the left panel and *The Wasteland* / *Death* tarot cards—deep canyon shadow umber (`#140d09`), scorched sienna (`#5c2c16`), dusty mesa terracotta (`#9e522d`), faded agave sage (`#4a5443`), and blazing midday sand (`#f4e8d1`).

### 2. Fonts

* **Google Fonts `<link>`:**
```html
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cinzel+Decorative:wght@700;900&family=Courier+Prime:ital,wght@0,400;0,700;1,400&display=swap">

```


* **Mapping:**
* `--font-display`: `'Cinzel Decorative', Georgia, serif` (carved woodcut/western playbill authority for titles and arcana names)
* `--font-mono`: `'Courier Prime', ui-monospace, monospace` (typewriter/telegraph tabular precision for timecodes, BPM, and metadata)



### 3. `:root` Block

```css
:root {
  /* Ground */
  --cyc-black: #140d09;            /* charred canyon shadow */
  --cyc-black-2: #1f140e;          /* scorched timber / dark earth */

  /* Palette ramp A — "structure" (canyon rock & sienna) */
  --cobalt-deep: #3d1e10;
  --cobalt: #6e351a;
  --cobalt-light: #a6572e;

  /* Palette ramp B — "atmosphere" (agave sage & sun-bleached ochre) */
  --rose-deep: #3a4033;
  --rose: #8c6239;
  --rose-light: #d9a05b;

  /* Action + illumination */
  --amber: #ff6b2b;                /* THE action color — campfire ember / flint spark */
  --amber-dim: #7a3314;
  --cyc-white: #f4e8d1;            /* sun-bleached parchment text */
  --cyc-white-dim: rgba(244, 232, 209, 0.16);

  /* Phase gradients (bottom→top, dark→light) */
  --cyc-night:    linear-gradient(to top, #140d09 0%, #1f140e 100%);
  --cyc-first:    linear-gradient(to top, #1f140e 0%, #3d1e10 100%);
  --cyc-dawn:     linear-gradient(to top, #3d1e10 0%, #6e351a 50%, #a6572e 100%);
  --cyc-day:      linear-gradient(to top, #a6572e 0%, #d9a05b 55%, #f4e8d1 100%);
  --cyc-blackout: linear-gradient(to top, #0d0805 0%, #140d09 100%);

  /* Typography */
  --font-display: 'Cinzel Decorative', Georgia, serif;
  --font-mono: 'Courier Prime', ui-monospace, monospace;

  /* Type scale */
  --text-display: clamp(1.75rem, 5vw, 2.125rem);
  --text-cue: 0.75rem;
  --text-data: 0.6875rem;
  --text-micro: 0.625rem;

  /* Spacing scale */
  --cyc-space-xs: 4px;  --cyc-space-sm: 8px;  --cyc-space-md: 16px;
  --cyc-space-lg: 24px; --cyc-space-xl: 40px;

  /* Motion */
  --cyc-ease: cubic-bezier(0.25, 0.1, 0.25, 1);
  --cyc-duration: 750ms;
  --cyc-duration-fast: 220ms;
}

```

### 4. Phase Table

| Phase | Gradient Token | Body Text Ink | `--phase-color` | `--phase-name` |
| --- | --- | --- | --- | --- |
| `opening` | `--cyc-night` | `#f4e8d1` | `#a6572e` | `"DEAD OF NIGHT"` |
| `rising` | `--cyc-first` | `#f4e8d1` | `#d9a05b` | `"FALSE DAWN"` |
| `midpoint` | `--cyc-dawn` | `#f4e8d1` | `#f4e8d1` | `"HIGH MESA"` |
| `climax` | `--cyc-day` | `#1f140e` | `#3d1e10` | `"HIGH NOON"` |
| `resolution` | `--cyc-blackout` | `#f4e8d1` | `#8c6239` | `"ASH & DUST"` |

### 5. Component CSS

```css
* { margin: 0; padding: 0; box-sizing: border-box; }

body {
  background: var(--cyc-black);
  color: var(--cyc-white);
  font-family: var(--font-mono);
  font-variant-numeric: tabular-nums;
}

/* Phase containers */
.stage.phase-opening    { background: var(--cyc-night); }
.stage.phase-rising     { background: var(--cyc-first); }
.stage.phase-midpoint   { background: var(--cyc-dawn); }
.stage.phase-climax     { background: var(--cyc-day); color: #1f140e; }
.stage.phase-resolution { background: var(--cyc-blackout); }

.now-phase { color: var(--phase-color, var(--cyc-white-dim)); }
.now-phase::before { content: var(--phase-name, "") " "; }
.phase-opening       { --phase-color: #a6572e; --phase-name: "DEAD OF NIGHT"; }
.phase-rising_action { --phase-color: #d9a05b; --phase-name: "FALSE DAWN"; }
.phase-midpoint      { --phase-color: #f4e8d1; --phase-name: "HIGH MESA"; }
.phase-climax        { --phase-color: #3d1e10; --phase-name: "HIGH NOON"; }
.phase-resolution    { --phase-color: #8c6239; --phase-name: "ASH & DUST"; }

/* Typography */
.np-title, .stage-brand, .studio-title {
  font-family: var(--font-display);
  font-size: var(--text-display);
  line-height: 1.1;
  letter-spacing: 0.18em;
  text-transform: uppercase;
}
.np-title.switching { opacity: 0.35; transition: opacity var(--cyc-duration-fast) var(--cyc-ease); }
.panel-now.updating { opacity: 0.7; }

/* Nav & Transport */
.topbar, .stage-topnav {
  border-bottom: 1px solid var(--cyc-white-dim);
  background: rgba(20, 13, 9, 0.85);
}
.topbar a.active, .stage-topnav a.active { color: var(--amber); }

.btn-play, .mode-btn, .style-btn, .cut-chip {
  background: transparent;
  color: var(--cyc-white);
  border: 1px solid var(--cyc-white-dim);
  font-family: var(--font-mono);
  font-size: var(--text-cue);
  letter-spacing: 0.16em;
  text-transform: uppercase;
  padding: var(--cyc-space-xs) var(--cyc-space-sm);
  cursor: pointer;
  transition: border-color var(--cyc-duration-fast) var(--cyc-ease), color var(--cyc-duration-fast) var(--cyc-ease);
}
.btn-play:hover, .mode-btn:hover, .style-btn:hover, .cut-chip:hover {
  border-color: var(--amber);
  color: var(--amber);
}
.btn-play.playing, .mode-btn.active, .style-btn.active,
.slot-audition.active, .sc-audition.active, .ss-mute.active, .ss-solo.active {
  background: rgba(255, 107, 43, 0.14);
  border-color: var(--amber);
  color: var(--amber);
}
.style-btn.loading { opacity: 0.5; border-style: dashed; }
.style-btn.error { border-color: #c93b2b; color: #c93b2b; }

/* Progress & Cue Rail */
.progress-bar { height: 2px; background: var(--cyc-white-dim); }
.progress-fill { background: var(--cyc-white); height: 100%; }
.timeline-track { border-top: 1px solid var(--cyc-white-dim); border-bottom: 1px solid var(--cyc-white-dim); }
.tl-segment { border-right: 1px solid var(--cyc-white-dim); color: var(--cyc-white); }
.tl-segment.active { background: rgba(217, 160, 91, 0.22); color: var(--amber); }
.tl-segment.armed .tl-armed {
  background: var(--amber);
  box-shadow: 0 0 8px var(--amber);
  animation: ember-pulse 1.4s infinite alternate;
}

/* Deal Houselights & Tarot Spread Cards */
.deal-slot {
  border-radius: 50%;
  border: 1px solid var(--cobalt-light);
  background: radial-gradient(circle, rgba(217, 160, 91, 0.25) 0%, rgba(20, 13, 9, 0.9) 75%);
  transition: transform var(--cyc-duration-fast) var(--cyc-ease), border-color var(--cyc-duration-fast) var(--cyc-ease);
}
.deal-slot.empty { border-style: dashed; opacity: 0.4; background: transparent; }
.deal-slot.keyboard-selected, .deal-slot:hover { border-color: var(--amber); box-shadow: 0 0 14px rgba(255, 107, 43, 0.35); }
.deal-slot.role-deepen { box-shadow: inset 0 0 12px var(--cobalt-light); }
.deal-slot.role-shift  { box-shadow: inset 0 0 12px var(--rose-light); }
.deal-slot.role-change { box-shadow: inset 0 0 12px var(--amber); }
.deal-slot.role-wild   { box-shadow: inset 0 0 14px #f4e8d1; }

.triptych-facedown, .card-plate, .variant-plate {
  background: #1f140e;
  border: 1px solid var(--rose-light);
  box-shadow: inset 0 0 0 3px #140d09, inset 0 0 0 4px rgba(217, 160, 91, 0.35);
  border-radius: 4px;
  transition: transform var(--cyc-duration-fast) var(--cyc-ease), opacity var(--cyc-duration-fast) var(--cyc-ease);
}
.triptych-facedown.selected, .variant-plate.active {
  border-color: var(--amber);
  box-shadow: 0 0 16px rgba(255, 107, 43, 0.3), inset 0 0 0 3px #140d09, inset 0 0 0 4px var(--amber);
  transform: translateY(-4px);
}
.triptych-facedown.dimmed { opacity: 0.38; }
.triptych-facedown.rev, .card-plate.reversed { transform: rotate(180deg); }

/* Seams, Tables & Chips */
.seam-card { border-left: 3px solid var(--cobalt-light); padding-left: var(--cyc-space-sm); }
.grade-excellent { border-left-color: #d9a05b; color: #d9a05b; }
.grade-good      { border-left-color: #7c8c6e; color: #9eb08e; }
.grade-usable    { border-left-color: #a6572e; color: #c97549; }
.grade-risky     { border-left-color: #c93b2b; color: #e05344; }

.kind-intro, .kind-verse, .kind-chorus, .kind-bridge, .kind-instrumental, .kind-outro {
  font-size: var(--text-micro);
  letter-spacing: 0.14em;
  text-transform: uppercase;
  padding: 2px 6px;
  border: 1px solid var(--cyc-white-dim);
}
.takes-table { width: 100%; border-collapse: collapse; font-size: var(--text-data); }
.takes-table th, .takes-table td { border-bottom: 1px solid var(--cyc-white-dim); padding: var(--cyc-space-xs) var(--cyc-space-sm); text-align: left; }

@keyframes ember-pulse {
  from { opacity: 0.55; }
  to   { opacity: 1; }
}

@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
  }
}

```

### 6. Role Mapping

* **Action Color:** Campfire Ember (`#ff6b2b`) replaces `--amber`.
* **Why it stays rare:** The surrounding canyon palette sits entirely within low-saturation umbers, dried sage, and muted terracotta. Introducing high-chroma orange-red (`#ff6b2b`) exclusively on active playback, armed cues, and selected tarot cards creates an unmistakable visual "spark" without breaking the sun-faded atmosphere.

---

---

# Styleset 2: Entropy and Atrophy ("The Oxidized Alloy")

### 1. Set Header

* **Name:** The Oxidized Alloy (`entropy`)
* **One-line thesis:** A claustrophobic, corroded noir apparatus of tarnished brass gears, verdigris copper, and tape-hiss static where every control feels mechanical and tension-wound.
* **Named Rules:**
1. **Corroded Chassis:** Surfaces mimic oil-stained concrete and oxidized brass (`#0a0c0a` to `#8f9e7a`), heavy and industrial rather than ethereal.
2. **Tension-Wound Geometry:** Sharp `2px` chamfers, dashed schematic dividers, and rigid tabular alignment echo cracked vinyl, cassette spools, and clockwork escapements.
3. **Tarnished Brass / Acid Phosphor Signal:** `--amber` becomes an oxidized-brass/sickly sulfur-gold (`#d4e157`), appearing like an oscilloscope trace or exposed gear tooth under tension.
4. **Stuttered Motion:** Transitions use crisp, mechanical cubic-bezier curves (`200ms–400ms`) rather than smooth fades.


* **Source-Image Palette Rationale:** Extracted from the center panel and *The Tower* / *The Underground* / *The Devil* cards—soot asphalt (`#0a0c0a`), oxidized verdigris slate (`#233329`), corroded moss-green (`#4a5d48`), aged parchment bone (`#d6d2c4`), and sulfur-acid signal (`#d4e157`).

### 2. Fonts

* **Google Fonts `<link>`:**
```html
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Syne:wght@700;800&family=Share+Tech+Mono&display=swap">

```


* **Mapping:**
* `--font-display`: `'Syne', Impact, sans-serif` (warped, heavy architectural tension for titles and arcana)
* `--font-mono`: `'Share Tech Mono', ui-monospace, monospace` (industrial oscillograph/tape-counter readout)



### 3. `:root` Block

```css
:root {
  /* Ground */
  --cyc-black: #0a0c0a;            /* soot & damp alley asphalt */
  --cyc-black-2: #121714;          /* oil-stained iron */

  /* Palette ramp A — "structure" (verdigris & corroded steel) */
  --cobalt-deep: #1b2922;
  --cobalt: #2f473b;
  --cobalt-light: #4d6e5d;

  /* Palette ramp B — "atmosphere" (tarnished brass & smog green) */
  --rose-deep: #333624;
  --rose: #5c613e;
  --rose-light: #8f9e7a;

  /* Action + illumination */
  --amber: #d4e157;                /* THE action color — acid phosphor / exposed brass tooth */
  --amber-dim: #666e26;
  --cyc-white: #d6d2c4;            /* aged newsprint / bone dial */
  --cyc-white-dim: rgba(214, 210, 196, 0.14);

  /* Phase gradients (bottom→top, dark→light) */
  --cyc-night:    linear-gradient(to top, #0a0c0a 0%, #121714 100%);
  --cyc-first:    linear-gradient(to top, #121714 0%, #1b2922 100%);
  --cyc-dawn:     linear-gradient(to top, #1b2922 0%, #333624 55%, #5c613e 100%);
  --cyc-day:      linear-gradient(to top, #4d6e5d 0%, #8f9e7a 55%, #d6d2c4 100%);
  --cyc-blackout: linear-gradient(to top, #050605 0%, #0a0c0a 100%);

  /* Typography */
  --font-display: 'Syne', Impact, sans-serif;
  --font-mono: 'Share Tech Mono', ui-monospace, monospace;

  /* Type scale */
  --text-display: clamp(1.75rem, 5vw, 2.125rem);
  --text-cue: 0.75rem;
  --text-data: 0.6875rem;
  --text-micro: 0.625rem;

  /* Spacing scale */
  --cyc-space-xs: 4px;  --cyc-space-sm: 8px;  --cyc-space-md: 16px;
  --cyc-space-lg: 24px; --cyc-space-xl: 40px;

  /* Motion */
  --cyc-ease: cubic-bezier(0.2, 0.9, 0.3, 1);
  --cyc-duration: 380ms;
  --cyc-duration-fast: 140ms;
}

```

### 4. Phase Table

| Phase | Gradient Token | Body Text Ink | `--phase-color` | `--phase-name` |
| --- | --- | --- | --- | --- |
| `opening` | `--cyc-night` | `#d6d2c4` | `#4d6e5d` | `"DEAD AIR"` |
| `rising` | `--cyc-first` | `#d6d2c4` | `#8f9e7a` | `"TENSION"` |
| `midpoint` | `--cyc-dawn` | `#d6d2c4` | `#d4e157` | `"FRACTURE"` |
| `climax` | `--cyc-day` | `#0a0c0a` | `#1b2922` | `"COLLAPSE"` |
| `resolution` | `--cyc-blackout` | `#d6d2c4` | `#5c613e` | `"STATIC"` |

### 5. Component CSS

```css
* { margin: 0; padding: 0; box-sizing: border-box; }

body {
  background: var(--cyc-black);
  color: var(--cyc-white);
  font-family: var(--font-mono);
  font-variant-numeric: tabular-nums;
}

/* Phase containers */
.stage.phase-opening    { background: var(--cyc-night); }
.stage.phase-rising     { background: var(--cyc-first); }
.stage.phase-midpoint   { background: var(--cyc-dawn); }
.stage.phase-climax     { background: var(--cyc-day); color: #0a0c0a; }
.stage.phase-resolution { background: var(--cyc-blackout); }

.now-phase { color: var(--phase-color, var(--cyc-white-dim)); }
.now-phase::before { content: "[" var(--phase-name, "") "] "; }
.phase-opening       { --phase-color: #4d6e5d; --phase-name: "DEAD AIR"; }
.phase-rising_action { --phase-color: #8f9e7a; --phase-name: "TENSION"; }
.phase-midpoint      { --phase-color: #d4e157; --phase-name: "FRACTURE"; }
.phase-climax        { --phase-color: #1b2922; --phase-name: "COLLAPSE"; }
.phase-resolution    { --phase-color: #5c613e; --phase-name: "STATIC"; }

/* Typography */
.np-title, .stage-brand, .studio-title {
  font-family: var(--font-display);
  font-weight: 800;
  font-size: var(--text-display);
  line-height: 1.05;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}
.np-title.switching { transform: skewX(-6deg); opacity: 0.4; }
.panel-now.updating { opacity: 0.65; }

/* Nav & Transport */
.topbar, .stage-topnav {
  border-bottom: 1px dashed var(--cyc-white-dim);
  background: rgba(10, 12, 10, 0.92);
}
.topbar a.active, .stage-topnav a.active { color: var(--amber); text-decoration: underline; }

.btn-play, .mode-btn, .style-btn, .cut-chip {
  background: #121714;
  color: var(--cyc-white);
  border: 1px solid var(--cobalt-light);
  border-radius: 2px;
  font-family: var(--font-mono);
  font-size: var(--text-cue);
  letter-spacing: 0.14em;
  text-transform: uppercase;
  padding: var(--cyc-space-xs) var(--cyc-space-sm);
  cursor: pointer;
  transition: all var(--cyc-duration-fast) var(--cyc-ease);
}
.btn-play:hover, .mode-btn:hover, .style-btn:hover, .cut-chip:hover {
  border-color: var(--amber);
  color: var(--amber);
}
.btn-play.playing, .mode-btn.active, .style-btn.active,
.slot-audition.active, .sc-audition.active, .ss-mute.active, .ss-solo.active {
  background: var(--amber);
  border-color: var(--amber);
  color: #0a0c0a;
  font-weight: 700;
}
.style-btn.loading { border-style: dotted; opacity: 0.6; }
.style-btn.error { border-color: #cf4a38; color: #cf4a38; }

/* Progress & Cue Rail */
.progress-bar { height: 3px; background: var(--cobalt-deep); }
.progress-fill { background: var(--cyc-white); height: 100%; }
.timeline-track { border-top: 1px solid var(--cobalt-light); border-bottom: 1px solid var(--cobalt-light); }
.tl-segment { border-right: 1px dashed var(--cyc-white-dim); }
.tl-segment.active { background: rgba(212, 225, 87, 0.18); color: var(--amber); }
.tl-segment.armed .tl-armed {
  background: var(--amber);
  animation: stutter-blink 0.9s steps(2, start) infinite;
}

/* Deal Houselights & Tarot Spread Cards */
.deal-slot {
  border-radius: 50%;
  border: 2px solid var(--cobalt-light);
  background: radial-gradient(circle, rgba(77, 110, 93, 0.25) 0%, #0a0c0a 70%);
}
.deal-slot.empty { border-style: dotted; opacity: 0.35; background: transparent; }
.deal-slot.keyboard-selected, .deal-slot:hover { border-color: var(--amber); box-shadow: 0 0 10px rgba(212, 225, 87, 0.4); }
.deal-slot.role-deepen { border-style: double; border-color: var(--cobalt-light); }
.deal-slot.role-shift  { border-color: var(--rose-light); }
.deal-slot.role-change { border-color: var(--amber); }
.deal-slot.role-wild   { border-color: var(--cyc-white); }

.triptych-facedown, .card-plate, .variant-plate {
  background: #121714;
  border: 1px solid var(--cobalt-light);
  outline: 1px dashed rgba(214, 210, 196, 0.2);
  outline-offset: -4px;
  border-radius: 2px;
}
.triptych-facedown.selected, .variant-plate.active {
  border-color: var(--amber);
  outline-color: var(--amber);
  box-shadow: 0 0 12px rgba(212, 225, 87, 0.28);
}
.triptych-facedown.dimmed { opacity: 0.3; filter: grayscale(0.8); }
.triptych-facedown.rev, .card-plate.reversed { transform: rotate(180deg); }

/* Seams, Tables & Chips */
.seam-card { border-left: 3px solid var(--cobalt-light); padding-left: var(--cyc-space-sm); }
.grade-excellent { border-left-color: #d4e157; color: #d4e157; }
.grade-good      { border-left-color: #8f9e7a; color: #8f9e7a; }
.grade-usable    { border-left-color: #a89956; color: #a89956; }
.grade-risky     { border-left-color: #cf4a38; color: #cf4a38; }

.kind-intro, .kind-verse, .kind-chorus, .kind-bridge, .kind-instrumental, .kind-outro {
  font-size: var(--text-micro);
  letter-spacing: 0.14em;
  text-transform: uppercase;
  padding: 2px 5px;
  background: #1b2922;
}
.takes-table { width: 100%; border-collapse: collapse; font-size: var(--text-data); }
.takes-table th, .takes-table td { border-bottom: 1px dashed var(--cyc-white-dim); padding: var(--cyc-space-xs) var(--cyc-space-sm); text-align: left; }

@keyframes stutter-blink {
  0%, 100% { opacity: 1; }
  50%      { opacity: 0.2; }
}

@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
  }
}

```

### 6. Role Mapping

* **Action Color:** Acid Phosphor / Tarnished Brass (`#d4e157`) replaces `--amber`.
* **Why it stays rare:** The entire canvas is built from desaturated verdigris, soot, and damp moss grays. High-luminance chartreuse-brass (`#d4e157`) cuts through the murk like an illuminated dial needle or active relay switch without introducing warm, comforting hues.

---

---

# Styleset 3: Blind Love Atheist ("The Astral Second-Line")

### 1. Set Header

* **Name:** The Astral Second-Line (`blind_love`)
* **One-line thesis:** A rain-slicked, hallucinatory New Orleans night where wrought-iron balconies dissolve into violet nebulae and brass-band gold illuminates the procession.
* **Named Rules:**
1. **Rain-Slicked Reflection:** Deep cosmic indigo and royal plum (`#090612` to `#4a2574`) carry 70%+ of the viewport like wet cobblestones reflecting neon and starlight.
2. **Pendulum Gold Rule:** `--amber` is mapped to hypnotic pocket-watch gold (`#ffd15c`), reserved for armed transitions, active stems, and selected arcana.
3. **Celestial Halos:** Circular Deal slots and tarot card plates carry soft radial luminescence (`box-shadow` halos) rather than hard mechanical borders.
4. **Stoned Parade Sway:** Transitions move with a slow, unhurried, lazy ease (`800ms` cubic-bezier) matching a half-time second-line groove.


* **Source-Image Palette Rationale:** Extracted from the right panel and *The Lovers* / *Judgement* / *Voodoo* tarot cards—midnight indigo (`#090612`), royal Mardi Gras violet (`#2c1654`), twilight amethyst (`#5c2d91`), candlelit orchid (`#b565a7`), and hypnotic timepiece gold (`#ffd15c`).

### 2. Fonts

* **Google Fonts `<link>`:**
```html
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cormorant+Garamond:ital,wght@0,600;0,700;1,600&family=Space+Mono:ital,wght@0,400;0,700;1,400&display=swap">

```


* **Mapping:**
* `--font-display`: `'Cormorant Garamond', Georgia, serif` (ornate wrought-iron/retro-futurist elegance for titles and arcana)
* `--font-mono`: `'Space Mono', ui-monospace, monospace` (retro-futurist cosmic telemetry for timecodes and metadata)



### 3. `:root` Block

```css
:root {
  /* Ground */
  --cyc-black: #090612;            /* wet midnight cobblestone */
  --cyc-black-2: #120b24;          /* deep cathedral shadow */

  /* Palette ramp A — "structure" (royal violet & twilight indigo) */
  --cobalt-deep: #1e123b;
  --cobalt: #3b2070;
  --cobalt-light: #6339b0;

  /* Palette ramp B — "atmosphere" (nebula magenta & candlelit orchid) */
  --rose-deep: #3d1847;
  --rose: #7a2e7a;
  --rose-light: #d47ab8;

  /* Action + illumination */
  --amber: #ffd15c;                /* THE action color — hypnotic pocket-watch gold */
  --amber-dim: #8c6d23;
  --cyc-white: #f3ebff;            /* starlight / moonlight pearl */
  --cyc-white-dim: rgba(243, 235, 255, 0.15);

  /* Phase gradients (bottom→top, dark→light) */
  --cyc-night:    linear-gradient(to top, #090612 0%, #120b24 100%);
  --cyc-first:    linear-gradient(to top, #120b24 0%, #1e123b 100%);
  --cyc-dawn:     linear-gradient(to top, #1e123b 0%, #3d1847 50%, #7a2e7a 100%);
  --cyc-day:      linear-gradient(to top, #6339b0 0%, #d47ab8 55%, #f3ebff 100%);
  --cyc-blackout: linear-gradient(to top, #05030a 0%, #090612 100%);

  /* Typography */
  --font-display: 'Cormorant Garamond', Georgia, serif;
  --font-mono: 'Space Mono', ui-monospace, monospace;

  /* Type scale */
  --text-display: clamp(1.85rem, 5.2vw, 2.25rem);
  --text-cue: 0.75rem;
  --text-data: 0.6875rem;
  --text-micro: 0.625rem;

  /* Spacing scale */
  --cyc-space-xs: 4px;  --cyc-space-sm: 8px;  --cyc-space-md: 16px;
  --cyc-space-lg: 24px; --cyc-space-xl: 40px;

  /* Motion */
  --cyc-ease: cubic-bezier(0.33, 0, 0.2, 1);
  --cyc-duration: 850ms;
  --cyc-duration-fast: 260ms;
}

```

### 4. Phase Table

| Phase | Gradient Token | Body Text Ink | `--phase-color` | `--phase-name` |
| --- | --- | --- | --- | --- |
| `opening` | `--cyc-night` | `#f3ebff` | `#6339b0` | `"RAINY VIGIL"` |
| `rising` | `--cyc-first` | `#f3ebff` | `#d47ab8` | `"SECOND LINE"` |
| `midpoint` | `--cyc-dawn` | `#f3ebff` | `#ffd15c` | `"HYPNOSIS"` |
| `climax` | `--cyc-day` | `#120b24` | `#3b2070` | `"SALVATION"` |
| `resolution` | `--cyc-blackout` | `#f3ebff` | `#7a2e7a` | `"NEBULA DRIFT"` |

### 5. Component CSS

```css
* { margin: 0; padding: 0; box-sizing: border-box; }

body {
  background: var(--cyc-black);
  color: var(--cyc-white);
  font-family: var(--font-mono);
  font-variant-numeric: tabular-nums;
}

/* Phase containers */
.stage.phase-opening    { background: var(--cyc-night); }
.stage.phase-rising     { background: var(--cyc-first); }
.stage.phase-midpoint   { background: var(--cyc-dawn); }
.stage.phase-climax     { background: var(--cyc-day); color: #120b24; }
.stage.phase-resolution { background: var(--cyc-blackout); }

.now-phase { color: var(--phase-color, var(--cyc-white-dim)); }
.now-phase::before { content: "✦ " var(--phase-name, "") " "; }
.phase-opening       { --phase-color: #6339b0; --phase-name: "RAINY VIGIL"; }
.phase-rising_action { --phase-color: #d47ab8; --phase-name: "SECOND LINE"; }
.phase-midpoint      { --phase-color: #ffd15c; --phase-name: "HYPNOSIS"; }
.phase-climax        { --phase-color: #3b2070; --phase-name: "SALVATION"; }
.phase-resolution    { --phase-color: #7a2e7a; --phase-name: "NEBULA DRIFT"; }

/* Typography */
.np-title, .stage-brand, .studio-title {
  font-family: var(--font-display);
  font-weight: 700;
  font-style: italic;
  font-size: var(--text-display);
  line-height: 1.08;
  letter-spacing: 0.14em;
  text-transform: uppercase;
}
.np-title.switching { opacity: 0.3; filter: blur(2px); transition: all var(--cyc-duration-fast) var(--cyc-ease); }
.panel-now.updating { opacity: 0.7; }

/* Nav & Transport */
.topbar, .stage-topnav {
  border-bottom: 1px solid var(--cyc-white-dim);
  background: rgba(9, 6, 18, 0.82);
  backdrop-filter: blur(6px);
}
.topbar a.active, .stage-topnav a.active { color: var(--amber); text-shadow: 0 0 8px rgba(255, 209, 92, 0.5); }

.btn-play, .mode-btn, .style-btn, .cut-chip {
  background: rgba(30, 18, 59, 0.45);
  color: var(--cyc-white);
  border: 1px solid var(--cobalt-light);
  border-radius: 999px;
  font-family: var(--font-mono);
  font-size: var(--text-cue);
  letter-spacing: 0.15em;
  text-transform: uppercase;
  padding: var(--cyc-space-xs) var(--cyc-space-md);
  cursor: pointer;
  transition: all var(--cyc-duration-fast) var(--cyc-ease);
}
.btn-play:hover, .mode-btn:hover, .style-btn:hover, .cut-chip:hover {
  border-color: var(--amber);
  color: var(--amber);
  box-shadow: 0 0 12px rgba(255, 209, 92, 0.25);
}
.btn-play.playing, .mode-btn.active, .style-btn.active,
.slot-audition.active, .sc-audition.active, .ss-mute.active, .ss-solo.active {
  background: rgba(255, 209, 92, 0.16);
  border-color: var(--amber);
  color: var(--amber);
  box-shadow: 0 0 14px rgba(255, 209, 92, 0.35);
}
.style-btn.loading { opacity: 0.5; }
.style-btn.error { border-color: #ff5c8a; color: #ff5c8a; }

/* Progress & Cue Rail */
.progress-bar { height: 2px; background: var(--cyc-white-dim); }
.progress-fill { background: linear-gradient(90deg, var(--rose-light), var(--amber)); height: 100%; }
.timeline-track { border-top: 1px solid var(--cyc-white-dim); border-bottom: 1px solid var(--cyc-white-dim); }
.tl-segment { border-right: 1px solid var(--cyc-white-dim); }
.tl-segment.active { background: rgba(212, 122, 184, 0.22); color: var(--amber); }
.tl-segment.armed .tl-armed {
  background: var(--amber);
  box-shadow: 0 0 12px var(--amber);
  animation: pendulum-glow 2s ease-in-out infinite alternate;
}

/* Deal Houselights & Tarot Spread Cards */
.deal-slot {
  border-radius: 50%;
  border: 1px solid var(--rose-light);
  background: radial-gradient(circle, rgba(212, 122, 184, 0.32) 0%, rgba(9, 6, 18, 0.92) 72%);
}
.deal-slot.empty { border-style: dashed; opacity: 0.35; background: transparent; }
.deal-slot.keyboard-selected, .deal-slot:hover {
  border-color: var(--amber);
  box-shadow: 0 0 18px rgba(255, 209, 92, 0.45);
}
.deal-slot.role-deepen { box-shadow: 0 0 14px var(--cobalt-light); }
.deal-slot.role-shift  { box-shadow: 0 0 14px var(--rose-light); }
.deal-slot.role-change { box-shadow: 0 0 16px var(--amber); }
.deal-slot.role-wild   { box-shadow: 0 0 18px var(--cyc-white); }

.triptych-facedown, .card-plate, .variant-plate {
  background: linear-gradient(160deg, #1e123b 0%, #090612 100%);
  border: 1px solid rgba(255, 209, 92, 0.45);
  border-radius: 6px;
  box-shadow: 0 4px 18px rgba(0, 0, 0, 0.6);
  transition: transform var(--cyc-duration-fast) var(--cyc-ease), box-shadow var(--cyc-duration-fast) var(--cyc-ease);
}
.triptych-facedown.selected, .variant-plate.active {
  border-color: var(--amber);
  box-shadow: 0 0 22px rgba(255, 209, 92, 0.45);
  transform: translateY(-5px);
}
.triptych-facedown.dimmed { opacity: 0.35; }
.triptych-facedown.rev, .card-plate.reversed { transform: rotate(180deg); }

/* Seams, Tables & Chips */
.seam-card { border-left: 3px solid var(--rose-light); padding-left: var(--cyc-space-sm); }
.grade-excellent { border-left-color: #ffd15c; color: #ffd15c; }
.grade-good      { border-left-color: #d47ab8; color: #d47ab8; }
.grade-usable    { border-left-color: #6339b0; color: #8c63d9; }
.grade-risky     { border-left-color: #ff5c8a; color: #ff5c8a; }

.kind-intro, .kind-verse, .kind-chorus, .kind-bridge, .kind-instrumental, .kind-outro {
  font-size: var(--text-micro);
  letter-spacing: 0.14em;
  text-transform: uppercase;
  padding: 2px 7px;
  border-radius: 999px;
  border: 1px solid var(--cyc-white-dim);
}
.takes-table { width: 100%; border-collapse: collapse; font-size: var(--text-data); }
.takes-table th, .takes-table td { border-bottom: 1px solid var(--cyc-white-dim); padding: var(--cyc-space-xs) var(--cyc-space-sm); text-align: left; }

@keyframes pendulum-glow {
  from { opacity: 0.45; transform: scale(0.95); }
  to   { opacity: 1; transform: scale(1.05); }
}

@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
  }
}

```

### 6. Role Mapping

* **Action Color:** Hypnotic Pocket-Watch Gold (`#ffd15c`) replaces `--amber`.
* **Why it stays rare:** Because the entire visual field operates inside cool violets, indigos, and magenta-orchids, warm metallic gold (`#ffd15c`)—echoing the dangling timepiece on the coffin and the brass bells of the second line—acts as a pure focal point exclusively for active selection and armed state transitions.

---

Would you like to test how these three stylesets transition in real time when switching between albums in `style_studio.rb` or `album_stage.rb`, or adjust any of the tarot card plate styling?