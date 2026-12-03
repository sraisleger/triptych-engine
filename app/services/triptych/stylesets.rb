module Triptych
  # Styleset registry for the Lab (/trip/lab).
  #
  # Each entry is a complete visual world: a Google Fonts URL, a full `:root`
  # token block (token names per docs/DESIGN_SYSTEM_REFERENCE.md §3), and a
  # component-rules block keyed to the shared class vocabulary. The Lab page
  # injects these verbatim into its inline stylesheet, so switching sets is a
  # pure CSS swap — markup, class names, and Stimulus hooks never change.
  #
  # Source: docs/gemini-design-response.md (meantime / entropy / blind_love),
  # app/assets/stylesheets/triptych/base.css + views/stage.rb (night control).
  module Stylesets
    Entry = Struct.new(:key, :name, :thesis, :fonts_url, :root_css, :component_css, keyword_init: true)

    FONTS_NIGHT = "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap"
    FONTS_MEANTIME = "https://fonts.googleapis.com/css2?family=Cinzel+Decorative:wght@700;900&family=Courier+Prime:ital,wght@0,400;0,700;1,400&display=swap"
    FONTS_ENTROPY = "https://fonts.googleapis.com/css2?family=Syne:wght@700;800&family=Share+Tech+Mono&display=swap"
    FONTS_BLIND_LOVE = "https://fonts.googleapis.com/css2?family=Cormorant+Garamond:ital,wght@0,600;0,700;1,600&family=Space+Mono:ital,wght@0,400;0,700;1,400&display=swap"

    # ── Control set: the current production world ────────────────────────────
    NIGHT_ROOT = <<~CSS
      :root {
        --cyc-black: #04040a;
        --cyc-black-2: #060714;
        --cobalt-deep: #101a3c;
        --cobalt: #2a3a6f;
        --cobalt-light: #3d5290;
        --rose-deep: #33204a;
        --rose: #5b2c46;
        --rose-light: #e08aa5;
        --amber: #ffb45e;
        --amber-dim: #8a6233;
        --cyc-white: #e8f4ff;
        --cyc-white-dim: rgba(232, 244, 255, 0.60);
        --cyc-night:    linear-gradient(to top, #04040a 0%, #060714 100%);
        --cyc-first:    linear-gradient(to top, #060714 0%, #101a3c 100%);
        --cyc-dawn:     linear-gradient(to top, #101a3c 0%, #33204a 50%, #5b2c46 100%);
        --cyc-day:      linear-gradient(to top, #5b2c46 0%, #e08aa5 50%, #e8e4d8 100%);
        --cyc-blackout: linear-gradient(to top, #04040a 0%, #04040a 100%);
        --font-display: 'Saira Stencil One', Impact, sans-serif;
        --font-mono: 'IBM Plex Mono', ui-monospace, 'SF Mono', monospace;
        --text-display: clamp(1.75rem, 5vw, 2.125rem);
        --text-cue: 0.75rem;
        --text-data: 0.6875rem;
        --text-micro: 0.625rem;
        --cyc-space-xs: 4px;  --cyc-space-sm: 8px;  --cyc-space-md: 16px;
        --cyc-space-lg: 24px; --cyc-space-xl: 40px;
        --cyc-ease: cubic-bezier(0.4, 0, 0.2, 1);
        --cyc-duration: 600ms;
        --cyc-duration-fast: 200ms;
      }
    CSS

    NIGHT_COMPONENTS = <<~CSS
      /* Phase containers */
      .stage.phase-opening    { background: var(--cyc-night); }
      .stage.phase-rising     { background: var(--cyc-first); }
      .stage.phase-midpoint   { background: var(--cyc-dawn); }
      .stage.phase-climax     { background: var(--cyc-day); color: #1a1a2e; }
      .stage.phase-resolution { background: var(--cyc-blackout); }

      .now-phase { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; font-weight: 600; display: inline-block; color: var(--phase-color, var(--cyc-white-dim)); }
      .now-phase::before { content: var(--phase-name, "") " "; }
      .phase-opening       { --phase-color: var(--cobalt-light); --phase-name: "NIGHT"; }
      .phase-rising_action { --phase-color: var(--cobalt-light); --phase-name: "FIRST LIGHT"; }
      .phase-midpoint      { --phase-color: var(--rose-light); --phase-name: "ROSE DAWN"; }
      .phase-climax        { --phase-color: var(--cyc-white); --phase-name: "WHITE DAY"; }
      .phase-resolution    { --phase-color: var(--cyc-white-dim); --phase-name: "BLACKOUT"; }

      /* Typography */
      .np-label, .panel-label { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
      .np-title, .stage-brand, .studio-title { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.24em; text-transform: uppercase; line-height: 1.1; }
      .np-title.switching { opacity: 0.3; }
      .np-meta { font-family: var(--font-mono); font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); }
      .panel-now.updating { opacity: 0.3; }

      /* Nav & transport — text with glow, no rectangles */
      .topbar, .stage-topnav { background: rgba(4, 4, 10, 0.85); }
      .topbar a, .stage-topnav a { color: var(--cobalt-light); text-decoration: none; text-transform: uppercase; letter-spacing: 0.14em; }
      .topbar a:hover, .topbar a.active, .stage-topnav a:hover, .stage-topnav a.active { color: var(--amber); }

      .btn-play, .btn-seek, .mode-btn, .cut-chip {
        background: transparent; border: none; border-radius: 0;
        color: var(--cyc-white); font-family: var(--font-mono); font-size: var(--text-cue);
        cursor: pointer; padding: var(--cyc-space-xs) var(--cyc-space-sm);
        transition: color var(--cyc-duration-fast) var(--cyc-ease);
        letter-spacing: 0.1em; text-transform: uppercase;
      }
      .btn-play:hover, .btn-seek:hover, .mode-btn:hover, .cut-chip:hover { color: var(--amber); }
      .btn-play.playing, .mode-btn.active,
      .slot-audition.active, .sc-audition.active, .ss-mute.active, .ss-solo.active { color: var(--amber); }
      .mode-btn { color: var(--cyc-white-dim); font-size: var(--text-micro); letter-spacing: 0.14em; }
      .cut-chip { font-size: var(--text-micro); color: var(--cyc-white-dim); }
      .cut-chip.kind-seam { color: var(--cobalt-light); }
      .cut-chip.kind-feedback { color: var(--amber-dim); }

      .style-btn {
        background: transparent; border: 1px solid var(--cobalt-deep); border-radius: 0;
        color: var(--cyc-white-dim); font-family: var(--font-mono); font-size: var(--text-cue);
        cursor: pointer; padding: var(--cyc-space-sm) var(--cyc-space-md);
        transition: all var(--cyc-duration-fast) var(--cyc-ease);
        letter-spacing: 0.1em; text-transform: uppercase;
      }
      .style-btn:hover { border-color: var(--cobalt-light); color: var(--cyc-white); }
      .style-btn.active { border-color: var(--amber); color: var(--amber); background: rgba(255, 180, 94, 0.05); }
      .style-btn.loading { opacity: 0.4; }
      .style-btn.error { border-color: var(--rose); color: var(--rose-light); }

      /* Progress & cue rail — thin lines */
      .progress-bar { height: 1px; background: var(--cyc-white-dim); }
      .progress-fill { height: 100%; background: var(--cyc-white); transition: width 0.2s linear; }
      .timeline-track { height: 1px; background: var(--cyc-white-dim); }
      .tl-segment { color: var(--cyc-white-dim); transition: opacity var(--cyc-duration-fast) var(--cyc-ease); }
      .tl-segment:hover { opacity: 0.7; }
      .tl-segment.active { opacity: 1; }
      .tl-segment.active .tl-kind { color: var(--cyc-white); font-weight: 600; }
      .tl-kind { color: var(--cyc-white-dim); }
      .tl-armed { background: var(--amber); animation: armed-pulse 1.5s ease-in-out infinite; }
      .tl-progress { background: var(--cyc-white); }

      /* Deal houselights — radial glow circles */
      .deal-slot { border-radius: 50%; background: transparent; transition: background var(--cyc-duration-fast) var(--cyc-ease); }
      .deal-slot::before {
        content: ''; position: absolute; inset: 0; border-radius: 50%;
        background: radial-gradient(circle at center, rgba(16, 26, 60, 0.4), transparent 70%);
        transition: background var(--cyc-duration-fast) var(--cyc-ease);
      }
      .deal-slot:hover::before, .deal-slot.keyboard-selected::before { background: radial-gradient(circle at center, rgba(255, 180, 94, 0.5), rgba(16, 26, 60, 0.3) 70%); }
      .deal-slot.empty { opacity: 0.3; }
      .deal-slot.role-deepen::before { background: radial-gradient(circle at center, rgba(42, 58, 111, 0.5), transparent 70%); }
      .deal-slot.role-shift::before  { background: radial-gradient(circle at center, rgba(91, 44, 70, 0.5), transparent 70%); }
      .deal-slot.role-change::before { background: radial-gradient(circle at center, rgba(224, 138, 165, 0.4), transparent 70%); }
      .deal-slot.role-wild::before   { background: radial-gradient(circle at center, rgba(255, 180, 94, 0.3), transparent 70%); }
      .slot-audition, .slot-commit, .sc-audition, .sc-commit {
        background: transparent; border: none; color: var(--cyc-white-dim);
        font-family: var(--font-mono); font-size: var(--text-cue); cursor: pointer;
        transition: color var(--cyc-duration-fast) var(--cyc-ease); padding: var(--cyc-space-xs) var(--cyc-space-sm);
      }
      .slot-audition:hover, .slot-commit:hover, .sc-audition:hover, .sc-commit:hover { color: var(--amber); }

      /* Seams — border-left grade accents */
      .seam-card { border-left: 1px solid var(--cyc-white-dim); padding-left: var(--cyc-space-md); }
      .seam-card.grade-excellent { border-left-color: var(--cyc-white); }
      .seam-card.grade-good      { border-left-color: var(--cobalt-light); }
      .seam-card.grade-usable    { border-left-color: var(--rose-light); }
      .seam-card.grade-risky     { border-left-color: var(--amber-dim); }
      .grade-excellent .grade-dot { background: var(--cyc-white); }
      .grade-good .grade-dot      { background: var(--cobalt-light); }
      .grade-usable .grade-dot    { background: var(--rose-light); }
      .grade-risky .grade-dot     { background: var(--amber-dim); }

      /* Spread cards — lettered on light */
      .triptych-facedown {
        border: none; border-radius: 50%;
        background: radial-gradient(circle at center, rgba(16, 26, 60, 0.6), rgba(4, 4, 10, 0.3));
        transition: background var(--cyc-duration-fast) var(--cyc-ease);
      }
      .triptych-facedown:hover { background: radial-gradient(circle at center, rgba(42, 58, 111, 0.8), rgba(4, 4, 10, 0.4)); }
      .triptych-facedown.selected { background: radial-gradient(circle at center, rgba(255, 180, 94, 0.3), rgba(16, 26, 60, 0.5)); }
      .triptych-facedown.dimmed { opacity: 0.2; }
      .triptych-card-plate, .card-plate, .variant-plate { background: transparent; border: none; position: relative; }
      .triptych-card-plate::before {
        content: ''; position: absolute; inset: 0;
        background: radial-gradient(ellipse at center, rgba(42, 58, 111, 0.15), transparent 70%);
        pointer-events: none;
      }

      /* Kind chips & tables */
      .kind-intro { background: var(--cobalt-deep); }
      .kind-verse { background: var(--cobalt); }
      .kind-chorus { background: var(--rose); }
      .kind-bridge { background: var(--rose-deep); }
      .kind-instrumental { background: var(--cobalt-deep); }
      .kind-outro { background: var(--cyc-black-2); }
      .takes-table th, .takes-table td { border-bottom: 1px solid var(--cyc-white-dim); }
      .filters a { color: var(--cobalt-light); }
      .filters a.active { color: var(--amber); }
      .text-cobalt-light { color: var(--cobalt-light) !important; }
      .text-rose-light { color: var(--rose-light) !important; }
      .text-cyc-white { color: var(--cyc-white) !important; }

      @keyframes armed-pulse { 0%, 100% { opacity: 0.4; } 50% { opacity: 1; } }

      @media (prefers-reduced-motion: reduce) {
        .triptych-facedown, .triptych-card-plate, .tl-armed { transition: none; animation: none; }
      }
    CSS

    # ── Set 1: Meantime — "The Sun-Bleached Canyon" ─────────────────────────
    MEANTIME_ROOT = <<~CSS
      :root {
        --cyc-black: #140d09;
        --cyc-black-2: #1f140e;
        --cobalt-deep: #3d1e10;
        --cobalt: #6e351a;
        --cobalt-light: #a6572e;
        --rose-deep: #3a4033;
        --rose: #8c6239;
        --rose-light: #d9a05b;
        --amber: #ff6b2b;
        --amber-dim: #7a3314;
        --cyc-white: #f4e8d1;
        --cyc-white-dim: rgba(244, 232, 209, 0.42);
        --cyc-night:    linear-gradient(to top, #140d09 0%, #1f140e 100%);
        --cyc-first:    linear-gradient(to top, #1f140e 0%, #3d1e10 100%);
        --cyc-dawn:     linear-gradient(to top, #3d1e10 0%, #6e351a 50%, #a6572e 100%);
        --cyc-day:      linear-gradient(to top, #a6572e 0%, #d9a05b 55%, #f4e8d1 100%);
        --cyc-blackout: linear-gradient(to top, #0d0805 0%, #140d09 100%);
        --font-display: 'Cinzel Decorative', Georgia, serif;
        --font-mono: 'Courier Prime', ui-monospace, monospace;
        --text-display: clamp(1.75rem, 5vw, 2.125rem);
        --text-cue: 0.75rem;
        --text-data: 0.6875rem;
        --text-micro: 0.625rem;
        --cyc-space-xs: 4px;  --cyc-space-sm: 8px;  --cyc-space-md: 16px;
        --cyc-space-lg: 24px; --cyc-space-xl: 40px;
        --cyc-ease: cubic-bezier(0.25, 0.1, 0.25, 1);
        --cyc-duration: 750ms;
        --cyc-duration-fast: 220ms;
      }
    CSS

    MEANTIME_COMPONENTS = <<~CSS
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
      .btn-seek {
        background: transparent; color: var(--cyc-white);
        border: 1px solid var(--cyc-white-dim); font-family: var(--font-mono);
        font-size: var(--text-cue); letter-spacing: 0.16em; text-transform: uppercase;
        padding: var(--cyc-space-xs) var(--cyc-space-sm); cursor: pointer;
      }
      .btn-seek:hover { border-color: var(--amber); color: var(--amber); }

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
      .tl-armed { background: var(--amber); }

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
      .triptych-card-plate {
        border: 1px solid var(--rose-light);
        box-shadow: inset 0 0 0 3px #140d09, inset 0 0 0 4px rgba(217, 160, 91, 0.35);
        border-radius: 4px;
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
      .seam-card.grade-excellent { border-left-color: #d9a05b; }
      .seam-card.grade-good      { border-left-color: #7c8c6e; }
      .seam-card.grade-usable    { border-left-color: #a6572e; }
      .seam-card.grade-risky     { border-left-color: #c93b2b; }
      .grade-excellent { border-left-color: #d9a05b; color: #d9a05b; }
      .grade-good      { border-left-color: #7c8c6e; color: #9eb08e; }
      .grade-usable    { border-left-color: #a6572e; color: #c97549; }
      .grade-risky     { border-left-color: #c93b2b; color: #e05344; }
      .grade-excellent .grade-dot { background: #d9a05b; }
      .grade-good .grade-dot      { background: #7c8c6e; }
      .grade-usable .grade-dot    { background: #a6572e; }
      .grade-risky .grade-dot     { background: #c93b2b; }

      .kind-intro, .kind-verse, .kind-chorus, .kind-bridge, .kind-instrumental, .kind-outro {
        font-size: var(--text-micro);
        letter-spacing: 0.14em;
        text-transform: uppercase;
        padding: 2px 6px;
        border: 1px solid var(--cyc-white-dim);
      }
      .takes-table { width: 100%; border-collapse: collapse; font-size: var(--text-data); }
      .takes-table th, .takes-table td { border-bottom: 1px solid var(--cyc-white-dim); padding: var(--cyc-space-xs) var(--cyc-space-sm); text-align: left; }
      .slot-audition, .slot-commit, .sc-audition, .sc-commit {
        background: transparent; border: 1px solid var(--cyc-white-dim); color: var(--cyc-white);
        font-family: var(--font-mono); font-size: var(--text-cue); cursor: pointer;
        padding: var(--cyc-space-xs) var(--cyc-space-sm); letter-spacing: 0.16em; text-transform: uppercase;
      }
      .slot-audition:hover, .slot-commit:hover, .sc-audition:hover, .sc-commit:hover { border-color: var(--amber); color: var(--amber); }
      .filters a { color: var(--rose-light); }
      .filters a.active { color: var(--amber); }
      .text-cobalt-light { color: var(--cobalt-light) !important; }
      .text-rose-light { color: var(--rose-light) !important; }
      .text-cyc-white { color: var(--cyc-white) !important; }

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
    CSS

    # ── Set 2: Entropy and Atrophy — "The Oxidized Alloy" ───────────────────
    ENTROPY_ROOT = <<~CSS
      :root {
        --cyc-black: #0a0c0a;
        --cyc-black-2: #121714;
        --cobalt-deep: #1b2922;
        --cobalt: #2f473b;
        --cobalt-light: #4d6e5d;
        --rose-deep: #333624;
        --rose: #5c613e;
        --rose-light: #8f9e7a;
        --amber: #d4e157;
        --amber-dim: #666e26;
        --cyc-white: #d6d2c4;
        --cyc-white-dim: rgba(214, 210, 196, 0.40);
        --cyc-night:    linear-gradient(to top, #0a0c0a 0%, #121714 100%);
        --cyc-first:    linear-gradient(to top, #121714 0%, #1b2922 100%);
        --cyc-dawn:     linear-gradient(to top, #1b2922 0%, #333624 55%, #5c613e 100%);
        --cyc-day:      linear-gradient(to top, #4d6e5d 0%, #8f9e7a 55%, #d6d2c4 100%);
        --cyc-blackout: linear-gradient(to top, #050605 0%, #0a0c0a 100%);
        --font-display: 'Syne', Impact, sans-serif;
        --font-mono: 'Share Tech Mono', ui-monospace, monospace;
        --text-display: clamp(1.75rem, 5vw, 2.125rem);
        --text-cue: 0.75rem;
        --text-data: 0.6875rem;
        --text-micro: 0.625rem;
        --cyc-space-xs: 4px;  --cyc-space-sm: 8px;  --cyc-space-md: 16px;
        --cyc-space-lg: 24px; --cyc-space-xl: 40px;
        --cyc-ease: cubic-bezier(0.2, 0.9, 0.3, 1);
        --cyc-duration: 380ms;
        --cyc-duration-fast: 140ms;
      }
    CSS

    ENTROPY_COMPONENTS = <<~CSS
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
      .btn-seek {
        background: #121714; color: var(--cyc-white);
        border: 1px solid var(--cobalt-light); border-radius: 2px;
        font-family: var(--font-mono); font-size: var(--text-cue);
        letter-spacing: 0.14em; text-transform: uppercase;
        padding: var(--cyc-space-xs) var(--cyc-space-sm); cursor: pointer;
      }
      .btn-seek:hover { border-color: var(--amber); color: var(--amber); }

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
      .tl-armed { background: var(--amber); }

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
      .triptych-card-plate {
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
      .seam-card.grade-excellent { border-left-color: #d4e157; }
      .seam-card.grade-good      { border-left-color: #8f9e7a; }
      .seam-card.grade-usable    { border-left-color: #a89956; }
      .seam-card.grade-risky     { border-left-color: #cf4a38; }
      .grade-excellent { border-left-color: #d4e157; color: #d4e157; }
      .grade-good      { border-left-color: #8f9e7a; color: #8f9e7a; }
      .grade-usable    { border-left-color: #a89956; color: #a89956; }
      .grade-risky     { border-left-color: #cf4a38; color: #cf4a38; }
      .grade-excellent .grade-dot { background: #d4e157; }
      .grade-good .grade-dot      { background: #8f9e7a; }
      .grade-usable .grade-dot    { background: #a89956; }
      .grade-risky .grade-dot     { background: #cf4a38; }

      .kind-intro, .kind-verse, .kind-chorus, .kind-bridge, .kind-instrumental, .kind-outro {
        font-size: var(--text-micro);
        letter-spacing: 0.14em;
        text-transform: uppercase;
        padding: 2px 5px;
        background: #1b2922;
      }
      .takes-table { width: 100%; border-collapse: collapse; font-size: var(--text-data); }
      .takes-table th, .takes-table td { border-bottom: 1px dashed var(--cyc-white-dim); padding: var(--cyc-space-xs) var(--cyc-space-sm); text-align: left; }
      .slot-audition, .slot-commit, .sc-audition, .sc-commit {
        background: #121714; border: 1px solid var(--cobalt-light); border-radius: 2px;
        color: var(--cyc-white); font-family: var(--font-mono); font-size: var(--text-cue);
        cursor: pointer; padding: var(--cyc-space-xs) var(--cyc-space-sm);
        letter-spacing: 0.14em; text-transform: uppercase;
      }
      .slot-audition:hover, .slot-commit:hover, .sc-audition:hover, .sc-commit:hover { border-color: var(--amber); color: var(--amber); }
      .filters a { color: var(--rose-light); }
      .filters a.active { color: var(--amber); }
      .text-cobalt-light { color: var(--cobalt-light) !important; }
      .text-rose-light { color: var(--rose-light) !important; }
      .text-cyc-white { color: var(--cyc-white) !important; }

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
    CSS

    # ── Set 3: Blind Love Atheist — "The Astral Second-Line" ────────────────
    BLIND_LOVE_ROOT = <<~CSS
      :root {
        --cyc-black: #090612;
        --cyc-black-2: #120b24;
        --cobalt-deep: #1e123b;
        --cobalt: #3b2070;
        --cobalt-light: #6339b0;
        --rose-deep: #3d1847;
        --rose: #7a2e7a;
        --rose-light: #d47ab8;
        --amber: #ffd15c;
        --amber-dim: #8c6d23;
        --cyc-white: #f3ebff;
        --cyc-white-dim: rgba(243, 235, 255, 0.42);
        --cyc-night:    linear-gradient(to top, #090612 0%, #120b24 100%);
        --cyc-first:    linear-gradient(to top, #120b24 0%, #1e123b 100%);
        --cyc-dawn:     linear-gradient(to top, #1e123b 0%, #3d1847 50%, #7a2e7a 100%);
        --cyc-day:      linear-gradient(to top, #6339b0 0%, #d47ab8 55%, #f3ebff 100%);
        --cyc-blackout: linear-gradient(to top, #05030a 0%, #090612 100%);
        --font-display: 'Cormorant Garamond', Georgia, serif;
        --font-mono: 'Space Mono', ui-monospace, monospace;
        --text-display: clamp(1.85rem, 5.2vw, 2.25rem);
        --text-cue: 0.75rem;
        --text-data: 0.6875rem;
        --text-micro: 0.625rem;
        --cyc-space-xs: 4px;  --cyc-space-sm: 8px;  --cyc-space-md: 16px;
        --cyc-space-lg: 24px; --cyc-space-xl: 40px;
        --cyc-ease: cubic-bezier(0.33, 0, 0.2, 1);
        --cyc-duration: 850ms;
        --cyc-duration-fast: 260ms;
      }
    CSS

    BLIND_LOVE_COMPONENTS = <<~CSS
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
      .btn-seek {
        background: rgba(30, 18, 59, 0.45); color: var(--cyc-white);
        border: 1px solid var(--cobalt-light); border-radius: 999px;
        font-family: var(--font-mono); font-size: var(--text-cue);
        letter-spacing: 0.15em; text-transform: uppercase;
        padding: var(--cyc-space-xs) var(--cyc-space-md); cursor: pointer;
      }
      .btn-seek:hover { border-color: var(--amber); color: var(--amber); box-shadow: 0 0 12px rgba(255, 209, 92, 0.25); }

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
      .tl-armed { background: var(--amber); }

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
      .triptych-card-plate {
        border: 1px solid rgba(255, 209, 92, 0.45);
        border-radius: 6px;
        box-shadow: 0 4px 18px rgba(0, 0, 0, 0.6);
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
      .seam-card.grade-excellent { border-left-color: #ffd15c; }
      .seam-card.grade-good      { border-left-color: #d47ab8; }
      .seam-card.grade-usable    { border-left-color: #6339b0; }
      .seam-card.grade-risky     { border-left-color: #ff5c8a; }
      .grade-excellent { border-left-color: #ffd15c; color: #ffd15c; }
      .grade-good      { border-left-color: #d47ab8; color: #d47ab8; }
      .grade-usable    { border-left-color: #6339b0; color: #8c63d9; }
      .grade-risky     { border-left-color: #ff5c8a; color: #ff5c8a; }
      .grade-excellent .grade-dot { background: #ffd15c; }
      .grade-good .grade-dot      { background: #d47ab8; }
      .grade-usable .grade-dot    { background: #6339b0; }
      .grade-risky .grade-dot     { background: #ff5c8a; }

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
      .slot-audition, .slot-commit, .sc-audition, .sc-commit {
        background: rgba(30, 18, 59, 0.45); border: 1px solid var(--cobalt-light);
        border-radius: 999px; color: var(--cyc-white); font-family: var(--font-mono);
        font-size: var(--text-cue); cursor: pointer; padding: var(--cyc-space-xs) var(--cyc-space-md);
        letter-spacing: 0.15em; text-transform: uppercase;
      }
      .slot-audition:hover, .slot-commit:hover, .sc-audition:hover, .sc-commit:hover {
        border-color: var(--amber); color: var(--amber); box-shadow: 0 0 12px rgba(255, 209, 92, 0.25);
      }
      .filters a { color: var(--rose-light); }
      .filters a.active { color: var(--amber); }
      .text-cobalt-light { color: var(--cobalt-light) !important; }
      .text-rose-light { color: var(--rose-light) !important; }
      .text-cyc-white { color: var(--cyc-white) !important; }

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
    CSS

    ALL = [
      Entry.new(
        key: "night",
        name: "Night Cyclorama",
        thesis: "Control set — current production world. Depthless cyc black, cobalt horizon, rose dawn, amber worklight.",
        fonts_url: FONTS_NIGHT,
        root_css: NIGHT_ROOT,
        component_css: NIGHT_COMPONENTS
      ),
      Entry.new(
        key: "meantime",
        name: "Meantime — The Sun-Bleached Canyon",
        thesis: "Sepia-and-ochre spaghetti-western expanse; etched hairlines, campfire-ember action spark.",
        fonts_url: FONTS_MEANTIME,
        root_css: MEANTIME_ROOT,
        component_css: MEANTIME_COMPONENTS
      ),
      Entry.new(
        key: "entropy",
        name: "Entropy and Atrophy — The Oxidized Alloy",
        thesis: "Corroded noir apparatus; verdigris + tarnished brass, dashed schematics, acid-phosphor action.",
        fonts_url: FONTS_ENTROPY,
        root_css: ENTROPY_ROOT,
        component_css: ENTROPY_COMPONENTS
      ),
      Entry.new(
        key: "blind_love",
        name: "Blind Love Atheist — The Astral Second-Line",
        thesis: "Rain-slicked New Orleans night; indigo nebulae, celestial halos, pocket-watch-gold action.",
        fonts_url: FONTS_BLIND_LOVE,
        root_css: BLIND_LOVE_ROOT,
        component_css: BLIND_LOVE_COMPONENTS
      )
    ].freeze

    BY_KEY = ALL.index_by(&:key).freeze
    DEFAULT_KEY = "night"

    module_function

    def all
      ALL
    end

    def fetch(key)
      BY_KEY[key.to_s] || BY_KEY[DEFAULT_KEY]
    end
  end
end
