module Triptych
  module Views
    # /trip/lab — experimental styling sandbox.
    #
    # Renders the shared Triptych class vocabulary (§7 of
    # docs/DESIGN_SYSTEM_REFERENCE.md) plus live spread/reading data under one
    # of the registered stylesets (Triptych::Stylesets). Switch sets via
    # ?set=<key>; markup and Stimulus hooks never change between sets — only
    # the injected :root tokens + component rules do.
    #
    # Not user-facing: a proving ground for new stylesets and new
    # spread/readings presentation ideas before they touch production views.
    class Lab < Triptych::ApplicationComponent
      # phase key -> container class (stage uses short "rising")
      PHASES = %w[opening rising midpoint climax resolution].freeze
      # phase key -> .now-phase class (uses full "rising_action")
      PHASE_LABEL_CLASSES = {
        "opening" => "phase-opening",
        "rising" => "phase-rising_action",
        "midpoint" => "phase-midpoint",
        "climax" => "phase-climax",
        "resolution" => "phase-resolution"
      }.freeze

      # Album-cover thirds in app/assets/images/LAB/, one per non-control set.
      COVER_ART = {
        "meantime" => "LAB/meantime.png",
        "entropy" => "LAB/entropy_and_atrophy.png",
        "blind_love" => "LAB/blind_love_atheist.png"
      }.freeze

      # Tarot proofs in app/assets/images/LAB/tarot/ — card-name slug -> png.
      TAROT_ART = %w[
        the_tower death the_devil judgement the_lovers the_saloon
        purgatory the_underworld the_wasteland voodoo ace_of_swords
      ].freeze

      def initialize(set:, sets:, spread:, reading:)
        @set = set
        @sets = sets
        @spread = spread
        @reading = reading
      end

      def view_template
        doctype
        html do
          head { render_head }
          body { render_body }
        end
      end

      private

      def render_head
        title { "Triptych Lab — #{@set.name}" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        csrf_meta_tags
        csp_meta_tag
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: @set.fonts_url)
        meta(name: "turbo-visit-control", content: "reload")
        meta(name: "turbo-cache-control", content: "no-cache")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
        javascript_importmap_tags
      end

      def render_body
        div(class: "lab") do
          render_lab_bar
          render_set_header
          render_triptych
          render_phase_strip
          render_specimens
          render_tarot_proofs
          render_spread_experiment
          render_reading_specimen
          render_lab_footer
        end
      end

      # ── Lab chrome ─────────────────────────────────────────────────────────

      def render_lab_bar
        div(class: "lab-topbar") do
          span(class: "lab-brand") { "TRIPTYCH — LAB" }
          div(class: "lab-sets") do
            @sets.each do |s|
              a(href: "/trip/lab?set=#{s.key}",
                data: { turbo: "false" },
                class: "lab-set#{s.key == @set.key ? ' active' : ''}") { s.key }
            end
          end
          a(href: "/trip/", class: "lab-prod") { "prod →" }
        end
      end

      def render_set_header
        div(class: "lab-note") { "experimental styleset sandbox — not a user-facing endpoint" }
        header(class: "lab-header") do
          div(class: "studio-title") { @set.name }
          div(class: "studio-subtitle") { @set.thesis }
        end
      end

      # The three album covers assemble into the 16:9 triptych; each third
      # switches the lab to that set. (Night is the control — text link only.)
      def render_triptych
        div(class: "lab-triptych") do
          COVER_ART.each do |key, src|
            a(href: "/trip/lab?set=#{key}",
              data: { turbo: "false" },
              class: "lab-panel#{key == @set.key ? ' active' : ''}",
              title: Triptych::Stylesets.fetch(key).name) do
              img(src: view_context.image_path(src), alt: "#{key} styleset cover")
              span(class: "lab-panel-tag") { key }
            end
          end
        end
      end

      def render_phase_strip
        div(class: "lab-phases") do
          PHASES.each do |phase|
            div(class: "lab-phase stage phase-#{phase}") do
              span(class: "now-phase #{PHASE_LABEL_CLASSES[phase]}")
            end
          end
        end
      end

      # ── Specimen cells — one per vocabulary family ─────────────────────────

      def render_specimens
        div(class: "lab-spec") do
          specimen("topbar") { specimen_topbar }
          specimen("typography") { specimen_typography }
          specimen("transport") { specimen_transport }
          specimen("cue rail") { specimen_cue_rail }
          specimen("buttons & chips") { specimen_buttons }
          specimen("deal houselights") { specimen_deal }
          specimen("seam cards") { specimen_seams }
          specimen("spread cards") { specimen_cards }
          specimen("kinds & grades") { specimen_kinds }
          specimen("table & filters") { specimen_table }
        end
      end

      def specimen(label, &block)
        div(class: "lab-cell") do
          div(class: "lab-cell-label") { label }
          yield
        end
      end

      def specimen_topbar
        div(class: "topbar") do
          h1 { "Triptych Ops" }
          nav do
            a(href: "#") { "Takes" }
            a(href: "#", class: "active") { "Active" }
          end
        end
      end

      def specimen_typography
        div(class: "panel-now") do
          div(class: "np-label") { "NOW PLAYING" }
          div(class: "np-title") { "MEANTIME" }
          div(class: "np-meta") do
            span(class: "now-kind") { "instrumental" }
            span(class: "dot") { "·" }
            span { "118.4 BPM" }
            span(class: "dot") { "·" }
            span { "4:02" }
          end
          div(class: "now-phase phase-midpoint")
        end
      end

      def specimen_transport
        div(class: "transport") do
          button(class: "btn-play") { "▶" }
          button(class: "btn-seek") { "◀◀ 10s" }
          button(class: "btn-seek") { "10s ▶▶" }
          div(class: "time-display") do
            span { "1:37" }
            span(class: "time-sep") { "/" }
            span { "4:02" }
          end
        end
        div(class: "progress-bar") do
          div(class: "progress-fill", style: "width: 38%")
        end
      end

      def specimen_cue_rail
        div(class: "timeline-track") do
          div(class: "tl-progress", style: "width: 38%")
          tl_segment("intro", 12)
          tl_segment("verse", 26)
          tl_segment("chorus", 30, active: true)
          tl_segment("bridge", 16, armed: true)
          tl_segment("outro", 16)
        end
      end

      def tl_segment(kind, width, active: false, armed: false)
        classes = ["tl-segment"]
        classes << "active" if active
        classes << "armed" if armed
        div(class: classes.join(" "), style: "width: #{width}%") do
          div(class: "tl-armed") if armed
          span(class: "tl-kind") { kind }
        end
      end

      def specimen_buttons
        div(class: "mode-switch") do
          button(class: "mode-btn") { "listen" }
          button(class: "mode-btn active") { "edit" }
          button(class: "mode-btn") { "mix" }
        end
        div(class: "style-buttons") do
          button(class: "style-btn") { span(class: "style-btn-label") { "studio" }; span(class: "style-btn-count") { "3" } }
          button(class: "style-btn active") { span(class: "style-btn-label") { "live" }; span(class: "style-btn-count") { "2" } }
          button(class: "style-btn loading") { span(class: "style-btn-label") { "demo" }; span(class: "style-btn-count") { "1" } }
          button(class: "style-btn error") { span(class: "style-btn-label") { "alt" }; span(class: "style-btn-count") { "4" } }
        end
        div(class: "cut-ribbon") do
          span(class: "ribbon-label") { "CUT" }
          button(class: "cut-chip kind-segment") { "verse a" }
          button(class: "cut-chip kind-seam") { "⇄ seam" }
          button(class: "cut-chip kind-segment") { "chorus b" }
          button(class: "cut-chip kind-feedback") { "✓ note" }
        end
      end

      def specimen_deal
        div(class: "deal-panel") do
          div(class: "deal-header") do
            span(class: "deal-title") { "THE DEAL" }
            span(class: "deal-sub") { "four candidates, one armed" }
          end
          div(class: "deal-slots") do
            deal_slot("deepen", 1, work: "Meantime", kind: "verse", grade: "good", score: "0.812")
            deal_slot("shift", 2, work: "Astro-Creep", kind: "chorus", grade: "excellent", score: "0.904", selected: true)
            deal_slot("change", 3, work: "Low Rider", kind: "bridge", grade: "usable", score: "0.671")
            deal_slot("wild", 4, work: "Surprise", kind: "outro", grade: "risky", score: "0.412")
            deal_slot("deepen", 5, empty: true)
          end
        end
      end

      def deal_slot(role, index, work: nil, kind: nil, grade: nil, score: nil, selected: false, empty: false)
        classes = "deal-slot role-#{role}"
        classes += " empty" if empty
        classes += " keyboard-selected" if selected
        div(id: "lab-slot-#{index}", class: classes) do
          div(class: "slot-role-header") do
            span(class: "slot-number") { index.to_s }
            span(class: "slot-role") { role }
          end
          if empty
            div(class: "slot-empty") do
              span(class: "slot-empty-icon") { "—" }
              span(class: "slot-empty-text") { "no #{role} available here" }
            end
          else
            div(class: "slot-content") do
              div(class: "slot-work") { work }
              div(class: "slot-meta") do
                span(class: "slot-kind") { kind }
                span(class: "slot-dot") { "·" }
                span { "118.0 BPM" }
              end
              div(class: "slot-score-row") do
                div(class: "seam-badge grade-#{grade}") do
                  span(class: "grade-dot")
                  span(class: "grade-score") { score }
                end
              end
            end
            div(class: "slot-actions") do
              button(class: "slot-audition") { "▷" }
              button(class: "slot-commit") { "⇄" }
            end
          end
        end
      end

      def specimen_seams
        div(class: "seams-panel") do
          seam_card("excellent", "time-locked", "Entropy and Atrophy", "chorus", "0.912", "+24ms")
          seam_card("good", "harmonic", "Blind Love Atheist", "verse", "0.764", "-12ms")
          seam_card("usable", "energy step", "Meantime", "bridge", "0.588", "+96ms")
          seam_card("risky", "wildcard", "The Ascension", "outro", "0.334", "+204ms")
        end
      end

      def seam_card(grade, relation, target, kind, score, offset)
        div(class: "seam-card grade-#{grade}") do
          div(class: "sc-main") do
            div(class: "sc-relation") { relation }
            div(class: "sc-target") do
              span { target }
              span(class: "sc-kind") { kind }
            end
            div(class: "sc-meta") do
              span { score }
              span(class: "dot") { "·" }
              span { grade }
              span(class: "dot") { "·" }
              span { offset }
            end
          end
          div(class: "sc-actions") do
            button(class: "sc-audition") { "▷" }
            button(class: "sc-commit") { "⇄" }
          end
        end
      end

      def specimen_cards
        div(class: "lab-facedown-row") do
          ["", "selected", "dimmed"].each do |state|
            button(class: "triptych-facedown#{state.empty? ? '' : " #{state}"}") do
              div(class: "cyc-facedown-mark") { span { "✦" } }
            end
          end
        end
        section(class: "triptych-card-plate") do
          div(class: "cyc-card-head") do
            div(class: "cyc-card-title-group") do
              span(class: "cyc-roman") { "XVII" }
              h3(class: "cyc-card-name") { "The Star" }
            end
            div(class: "cyc-card-meta") do
              span(class: "text-rose-light") { "Midpoint" }
            end
          end
          div(class: "cyc-card-body") do
            p(class: "cyc-card-meaning") { "hope · renewal · quiet signal" }
          end
          div(class: "cyc-axis-tags") do
            span(class: "cyc-axis-tag") { plain "Domain: "; span { "night" } }
            span(class: "cyc-axis-tag") { plain "Selects: "; span { "sparse" } }
          end
        end
        div(class: "lab-plate-row") do
          div(class: "variant-plate") { span(class: "lab-plate-tag") { "variant-plate" } }
          div(class: "variant-plate active") { span(class: "lab-plate-tag") { "variant-plate active" } }
        end
      end

      def specimen_kinds
        div(class: "lab-chip-row") do
          %w[intro verse chorus bridge instrumental outro].each do |k|
            span(class: "kind-#{k}") { k }
          end
        end
        div(class: "lab-chip-row") do
          %w[excellent good usable risky].each do |g|
            div(class: "seam-badge grade-#{g}") do
              span(class: "grade-dot")
              span(class: "grade-score") { g }
            end
          end
        end
      end

      def specimen_table
        div(class: "filters") do
          a(href: "#") { "All" }
          a(href: "#", class: "active") { "Ready" }
          a(href: "#") { "Pending" }
          a(href: "#") { "Failed" }
        end
        table(class: "takes-table") do
          thead do
            tr do
              %w[Work Kind BPM Sections Status].each { |h| th { h } }
            end
          end
          tbody do
            tr { td { "Meantime" }; td { "vocal" }; td { "118.4" }; td { "7" }; td { "ready" } }
            tr { td { "Entropy and Atrophy" }; td { "instrumental" }; td { "96.0" }; td { "5" }; td { "ready" } }
            tr { td { "Blind Love Atheist" }; td { "vocal" }; td { "141.2" }; td { "9" }; td { "pending" } }
          end
        end
      end

      # All deck proofs under the active set — plate frames show how each
      # world treats card art (border, radius, glow, selection ring).
      def render_tarot_proofs
        div(class: "lab-zone") do
          div(class: "lab-zone-label") { "ARTWORK — TAROT PROOFS" }
          div(class: "lab-tarot-grid") do
            TAROT_ART.each do |slug|
              active = %w[the_tower the_lovers].include?(slug)
              figure(class: "variant-plate lab-tarot#{active ? ' active' : ''}") do
                img(src: view_context.image_path("LAB/tarot/#{slug}.png"),
                    alt: tarot_title(slug))
                figcaption { tarot_title(slug) }
              end
            end
          end
        end
      end

      def tarot_title(slug)
        slug.tr("_", " ").split.map(&:capitalize).join(" ")
      end

      # Card art path for a spread card, if a proof exists for its name.
      def tarot_art(card)
        slug = card.card_name.to_s.downcase.gsub(/[^a-z0-9]+/, "_").gsub(/\A_|_\z/, "")
        TAROT_ART.include?(slug) ? view_context.image_path("LAB/tarot/#{slug}.png") : nil
      end

      # ── Experiment zones — live data under the active set ──────────────────

      def render_spread_experiment
        div(class: "lab-zone") do
          div(class: "lab-zone-label") { "EXPERIMENT — SPREAD AS RUNNING ORDER" }
          if @spread
            render_running_order
            div(class: "lab-plates") do
              @spread.phase_cards.each do |card|
                render Triptych::Views::Spreads::CardPlate.new(card: card)
              end
            end
          else
            render_no_spread
          end
        end
      end

      # The spread read as a playlist cue sheet: each card is a phase slot in
      # the running order, lettered with its constraint axes. Prototype for
      # "draw → curated playlist" presentation ideas.
      def render_running_order
        div(class: "lab-run-meta") do
          plain "Anchor: "
          span(class: "lab-run-anchor") { @spread.anchor_card_name }
          plain " · #{@spread.alignment} · #{@spread.template_name} · "
          plain "drawn #{@spread.drawn_at.strftime('%b %d %H:%M')}"
        end
        div(class: "lab-run") do
          @spread.phase_cards.each do |card|
            div(class: "lab-run-card #{phase_label_class(card.phase)}") do
              span(class: "lab-run-pos") { card.position.to_s.rjust(2, "0") }
              span(class: "now-phase #{phase_label_class(card.phase)}")
              if (art = tarot_art(card))
                img(class: "lab-run-art", src: art, alt: card.card_name)
              end
              div(class: "lab-run-name") { card.card_name }
              div(class: "lab-run-sub") do
                span { card.reversed? ? "reversed" : "upright" }
                if card.suit
                  span(class: "dot") { "·" }
                  span { card.suit }
                end
              end
              axis = card.axis || {}
              if (tags = axis_tags(axis)).any?
                div(class: "lab-run-axis") { tags.each { |t| span(class: "cyc-axis-tag") { t } } }
              end
            end
          end
        end
      end

      def axis_tags(axis)
        a = axis.with_indifferent_access
        tags = []
        tags << "domain: #{a[:domain]}" if a[:domain].present?
        tags << "selects: #{Array(a[:selects]).join(', ')}" if a[:selects].present?
        tags << "vocal" if a[:require_vocal]
        tags << "instrumental" if a[:prefer_instrumental]
        tags << "arr: #{a[:arrangement_bias]}" if a[:arrangement_bias].present?
        tags << "density: #{a[:density]}" if a[:density].present?
        tags
      end

      def phase_label_class(phase)
        PHASE_LABEL_CLASSES[phase.to_s.sub(/\Aphase-/, "")] || "phase-#{phase}"
      end

      def render_no_spread
        div(class: "lab-draw") do
          div(class: "lab-facedown-row") do
            4.times do
              button(class: "triptych-facedown") do
                div(class: "cyc-facedown-mark") { span { "✦" } }
              end
            end
          end
          p(class: "lab-draw-hint") do
            plain "no active spread — draw one at "
            a(href: "/trip/") { "/trip" }
            plain " to populate this zone"
          end
        end
      end

      def render_reading_specimen
        return unless @reading
        r = @reading
        div(class: "lab-zone") do
          div(class: "lab-zone-label") { "EXPERIMENT — SONG READING" }
          article(class: "reading") do
            header(class: "reading-head") do
              span(class: "pos") { r.position.to_s }
              h2 { r.title }
              if r.work
                span(class: "work-link") { r.work.title }
              else
                span(class: "work-missing") { "unlinked" }
              end
            end
            div(class: "hexagram") do
              span(class: "hex-num") { "Hexagram #{r.hexagram_number}" }
              span(class: "hex-name") { r.hexagram_name }
            end
            div(class: "cards") do
              r.card_images.each do |card|
                figure(class: card[:reversed] ? "card rev" : "card") do
                  img(src: card_src(card), alt: card[:name] + (card[:reversed] ? " reversed" : ""))
                  figcaption { card[:name] }
                end
              end
            end
            p(class: "prose") { r.prose }
          end
        end
      end

      def card_src(card)
        view_context.image_path("#{card[:dir]}/#{card[:file]}")
      end

      def render_lab_footer
        div(class: "lab-foot") do
          plain "stylesets: "
          plain @sets.map(&:key).join(" · ")
          plain " — source: docs/gemini-design-response.md — contract: docs/DESIGN_SYSTEM_REFERENCE.md"
        end
      end

      # ── CSS: styleset tokens + lab scaffold (layout only) + set components ──

      def css
        <<~CSS
          #{@set.root_css}
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body {
            font-family: var(--font-mono); background: var(--cyc-black);
            color: var(--cyc-white); font-size: var(--text-data); line-height: 1.5;
            min-height: 100vh;
          }

          /* ── Lab chrome — layout only, token-aware ── */
          .lab { max-width: 1080px; margin: 0 auto; padding: var(--cyc-space-lg); }
          .lab-topbar { display: flex; align-items: center; gap: var(--cyc-space-md); padding: var(--cyc-space-sm) 0; flex-wrap: wrap; }
          .lab-brand { font-family: var(--font-display); font-size: var(--text-micro); letter-spacing: 0.24em; color: var(--cyc-white-dim); }
          .lab-sets { display: flex; gap: var(--cyc-space-xs); flex-wrap: wrap; }
          .lab-set { color: var(--cyc-white-dim); text-decoration: none; font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; padding: 2px 6px; border: 1px solid transparent; }
          .lab-set:hover { color: var(--cyc-white); }
          .lab-set.active { color: var(--amber); border-color: var(--amber); }
          .lab-prod { margin-left: auto; color: var(--cyc-white-dim); text-decoration: none; font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; }
          .lab-prod:hover { color: var(--amber); }
          .lab-note { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin: var(--cyc-space-md) 0 var(--cyc-space-sm); }
          .lab-header { text-align: center; margin: var(--cyc-space-md) 0 var(--cyc-space-lg); }
          .studio-title { display: block; }
          .studio-subtitle { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-top: var(--cyc-space-sm); }

          /* ── Phase strip ── */
          .lab-phases { display: grid; grid-template-columns: repeat(5, 1fr); gap: var(--cyc-space-xs); margin-bottom: var(--cyc-space-lg); }
          .lab-phase { min-height: 72px; display: flex; align-items: flex-end; justify-content: center; padding: var(--cyc-space-sm); }

          /* ── Specimen grid ── */
          .lab-spec { display: grid; grid-template-columns: 1fr 1fr; gap: var(--cyc-space-lg); margin-bottom: var(--cyc-space-xl); }
          .lab { --lab-hairline: color-mix(in srgb, var(--cyc-white) 13%, transparent); }
          .lab-cell { border-top: 1px solid var(--lab-hairline); padding: var(--cyc-space-sm) 0 var(--cyc-space-md); }
          .lab-cell-label { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-md); }
          @media (max-width: 760px) { .lab-spec { grid-template-columns: 1fr; } .lab-phases { grid-template-columns: repeat(2, 1fr); } }

          /* ── Specimen structure — neutral, no skin ── */
          .topbar { display: flex; align-items: center; gap: var(--cyc-space-md); padding: var(--cyc-space-sm) var(--cyc-space-md); }
          .topbar h1 { font-family: var(--font-display); font-size: var(--text-cue); letter-spacing: 0.24em; text-transform: uppercase; }
          .topbar nav { margin-left: auto; }
          .topbar nav a { margin-left: var(--cyc-space-md); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; text-decoration: none; }
          .panel-now { display: block; }
          .np-label { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-xs); }
          .np-meta { display: flex; gap: var(--cyc-space-xs); align-items: center; font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); margin-top: var(--cyc-space-xs); }
          .dot { color: var(--cyc-white-dim); }
          .now-kind { text-transform: uppercase; }
          .now-phase { margin-top: var(--cyc-space-xs); display: inline-block; }
          .transport { display: flex; align-items: center; gap: var(--cyc-space-md); margin-bottom: var(--cyc-space-sm); flex-wrap: wrap; }
          .time-display { font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); margin-left: auto; }
          .time-sep { margin: 0 var(--cyc-space-xs); }
          .progress-bar { width: 100%; }
          .timeline-track { position: relative; display: flex; height: 24px; align-items: stretch; }
          .tl-segment { position: relative; cursor: pointer; display: block; }
          .tl-kind { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; position: absolute; top: 100%; left: 50%; transform: translateX(-50%); margin-top: 4px; white-space: nowrap; }
          .tl-armed { position: absolute; top: -6px; bottom: -6px; width: 2px; left: 0; pointer-events: none; }
          .tl-progress { position: absolute; top: -3px; left: 0; height: 3px; z-index: 1; pointer-events: none; }
          .mode-switch { display: flex; gap: var(--cyc-space-md); margin-bottom: var(--cyc-space-md); }
          .style-buttons { display: flex; flex-wrap: wrap; gap: var(--cyc-space-sm); margin-bottom: var(--cyc-space-md); }
          .style-btn { display: flex; align-items: center; gap: var(--cyc-space-xs); }
          .style-btn-count { font-size: var(--text-micro); color: var(--cyc-white-dim); }
          .cut-ribbon { display: flex; align-items: center; gap: var(--cyc-space-xs); overflow-x: auto; white-space: nowrap; padding: var(--cyc-space-sm) 0; }
          .ribbon-label { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); flex-shrink: 0; }
          .deal-header { display: flex; align-items: baseline; gap: var(--cyc-space-sm); margin-bottom: var(--cyc-space-md); }
          .deal-title { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
          .deal-sub { font-size: var(--text-micro); color: var(--cyc-white-dim); }
          .deal-slots { display: flex; gap: var(--cyc-space-md); flex-wrap: wrap; }
          .deal-slot { position: relative; width: 96px; height: 96px; display: flex; flex-direction: column; align-items: center; justify-content: center; cursor: pointer; flex-shrink: 0; }
          .slot-role-header { display: flex; align-items: center; gap: var(--cyc-space-xs); position: relative; z-index: 1; }
          .slot-number { font-size: var(--text-micro); color: var(--cyc-white-dim); font-weight: 600; }
          .slot-role { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; font-weight: 600; color: var(--cyc-white-dim); }
          .slot-empty { text-align: center; position: relative; z-index: 1; }
          .slot-empty-icon { display: block; }
          .slot-empty-text { font-size: var(--text-micro); color: var(--cyc-white-dim); display: block; margin-top: 2px; }
          .slot-content { position: relative; z-index: 1; text-align: center; }
          .slot-work { font-weight: 500; font-size: var(--text-data); color: var(--cyc-white); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 80px; }
          .slot-meta { font-size: var(--text-micro); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: flex; gap: 2px; justify-content: center; }
          .slot-kind { text-transform: uppercase; }
          .slot-score-row { display: flex; justify-content: center; margin-top: 2px; position: relative; z-index: 1; }
          .slot-actions { display: flex; gap: var(--cyc-space-xs); position: relative; z-index: 1; }
          .seam-badge { display: inline-flex; align-items: center; gap: 4px; }
          .grade-dot { width: 6px; height: 6px; border-radius: 50%; display: inline-block; }
          .grade-score { font-size: var(--text-micro); font-variant-numeric: tabular-nums; }
          .seams-panel { display: flex; flex-direction: column; }
          .seam-card { display: flex; align-items: center; gap: var(--cyc-space-md); padding: var(--cyc-space-xs) 0 var(--cyc-space-xs) var(--cyc-space-sm); margin-bottom: 2px; }
          .sc-main { flex: 1; min-width: 0; }
          .sc-relation { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
          .sc-target { font-weight: 500; margin: 2px 0; display: flex; gap: var(--cyc-space-xs); align-items: center; }
          .sc-kind { font-size: var(--text-micro); text-transform: uppercase; }
          .sc-meta { font-size: var(--text-micro); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: flex; gap: var(--cyc-space-xs); }
          .sc-actions { display: flex; gap: var(--cyc-space-xs); flex-shrink: 0; }
          .lab-facedown-row { display: flex; gap: var(--cyc-space-md); margin-bottom: var(--cyc-space-md); }
          .triptych-facedown { aspect-ratio: 1; width: 72px; cursor: pointer; position: relative; flex-shrink: 0; }
          .cyc-facedown-mark { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; color: var(--cyc-white-dim); font-size: 1.25rem; }
          .triptych-card-plate { display: block; padding: var(--cyc-space-md); margin-bottom: var(--cyc-space-sm); }
          .cyc-card-head { display: flex; align-items: flex-start; justify-content: space-between; margin-bottom: var(--cyc-space-xs); }
          .cyc-card-title-group { display: flex; align-items: baseline; gap: var(--cyc-space-sm); }
          .cyc-roman { font-size: var(--text-micro); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); }
          .cyc-card-name { font-size: var(--text-cue); font-weight: 500; }
          .cyc-card-meta { display: flex; gap: var(--cyc-space-xs); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; }
          .cyc-card-meaning { font-size: var(--text-micro); line-height: 1.6; color: var(--cyc-white-dim); }
          .cyc-axis-tags { display: flex; flex-wrap: wrap; gap: var(--cyc-space-sm); margin-top: var(--cyc-space-xs); }
          .cyc-axis-tag { font-size: var(--text-micro); color: var(--cyc-white-dim); }
          .lab-plate-row { display: flex; gap: var(--cyc-space-md); }
          .lab-plate-row .variant-plate { width: 120px; height: 72px; display: flex; align-items: center; justify-content: center; }
          .lab-plate-tag { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; color: var(--cyc-white-dim); }
          .lab-chip-row { display: flex; flex-wrap: wrap; gap: var(--cyc-space-sm); margin-bottom: var(--cyc-space-sm); align-items: center; }
          .filters { display: flex; gap: var(--cyc-space-md); margin-bottom: var(--cyc-space-sm); }
          .filters a { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; text-decoration: none; }

          /* ── Triptych selector — three covers as one 16:9 ── */
          .lab-triptych { display: flex; width: 100%; aspect-ratio: 16/9; margin-bottom: var(--cyc-space-lg); }
          .lab-panel { position: relative; flex: 1 1 0; min-width: 0; display: block; overflow: hidden; opacity: 0.82; transition: opacity var(--cyc-duration-fast) var(--cyc-ease); }
          .lab-panel:hover { opacity: 1; }
          .lab-panel.active { opacity: 1; outline: 2px solid var(--amber); outline-offset: -2px; }
          .lab-panel img { width: 100%; height: 100%; object-fit: cover; display: block; }
          .lab-panel-tag { position: absolute; left: var(--cyc-space-sm); bottom: var(--cyc-space-sm); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.16em; color: #fff; text-shadow: 0 1px 6px rgba(0, 0, 0, 0.9); }

          /* ── Experiment zones ── */
          .lab-zone { border-top: 1px solid var(--lab-hairline); padding-top: var(--cyc-space-md); margin-bottom: var(--cyc-space-xl); }
          .lab-tarot-grid { display: flex; flex-wrap: wrap; gap: var(--cyc-space-md); }
          .lab-tarot { width: 96px; margin: 0; padding: var(--cyc-space-xs); }
          .lab-tarot img { width: 100%; display: block; }
          .lab-tarot figcaption { font-size: var(--text-micro); color: var(--cyc-white-dim); margin-top: var(--cyc-space-xs); line-height: 1.4; }
          .lab-run-art { width: 100%; display: block; margin-top: var(--cyc-space-xs); }
          .lab-zone-label { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--amber); margin-bottom: var(--cyc-space-md); }
          .lab-run-meta { font-size: var(--text-micro); color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-md); }
          .lab-run-anchor { color: var(--amber); }
          .lab-run { display: grid; grid-template-columns: repeat(auto-fit, minmax(150px, 1fr)); gap: var(--cyc-space-sm); margin-bottom: var(--cyc-space-lg); }
          .lab-run-card { border-top: 2px solid var(--phase-color, var(--cyc-white-dim)); padding: var(--cyc-space-sm) 0; }
          .lab-run-pos { font-size: var(--text-micro); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: block; }
          .lab-run-name { font-family: var(--font-display); font-size: var(--text-cue); letter-spacing: 0.12em; text-transform: uppercase; margin-top: var(--cyc-space-xs); }
          .lab-run-sub { font-size: var(--text-micro); color: var(--cyc-white-dim); display: flex; gap: var(--cyc-space-xs); margin-top: 2px; }
          .lab-run-axis { display: flex; flex-wrap: wrap; gap: var(--cyc-space-xs); margin-top: var(--cyc-space-xs); }
          .lab-plates { display: grid; grid-template-columns: 1fr; gap: var(--cyc-space-sm); }
          .lab-draw { text-align: center; padding: var(--cyc-space-lg) 0; }
          .lab-draw .lab-facedown-row { justify-content: center; }
          .lab-draw-hint { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-top: var(--cyc-space-md); }
          .lab-draw-hint a { color: var(--amber); text-decoration: none; }

          /* ── Reading specimen (mirrors readings.rb structure) ── */
          .reading-head { display: flex; align-items: baseline; gap: var(--cyc-space-sm); flex-wrap: wrap; }
          .pos { font-family: var(--font-display); color: var(--cyc-white-dim); font-size: var(--text-cue); letter-spacing: 0.14em; }
          .reading-head h2 { font-family: var(--font-display); font-size: var(--text-cue); letter-spacing: 0.14em; text-transform: uppercase; }
          .work-link { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cobalt-light); }
          .work-missing { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
          .hexagram { margin-top: var(--cyc-space-xs); display: flex; gap: var(--cyc-space-sm); align-items: baseline; }
          .hex-num { color: var(--amber); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; }
          .hex-name { color: var(--cyc-white-dim); font-size: var(--text-micro); font-style: italic; }
          .cards { display: flex; flex-wrap: wrap; gap: var(--cyc-space-sm); margin-top: var(--cyc-space-md); }
          .card { width: 96px; }
          .card img { width: 96px; display: block; opacity: 0.9; }
          .card figcaption { font-size: var(--text-micro); color: var(--cyc-white-dim); margin-top: 4px; line-height: 1.4; }
          .prose { margin-top: var(--cyc-space-md); max-width: 60rem; color: var(--cyc-white); opacity: 0.75; line-height: 1.7; }

          .lab-foot { border-top: 1px solid var(--lab-hairline); padding-top: var(--cyc-space-md); font-size: var(--text-micro); color: var(--cyc-white-dim); padding-bottom: var(--cyc-space-xl); }

          /* ── Active styleset component rules ── */
          #{@set.component_css}
        CSS
      end
    end
  end
end
