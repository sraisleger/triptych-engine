module Triptych
  module Views
    # Album maker (spec §5.6 / Phase 4): works picker with order numbers +
    # per-track base-take overrides, three variant rows (name + cohort), and
    # — on edit — the honest per-track × variant resolution badges. Plain
    # HTML form, no JS. Night Cyclorama tokens copied at view level.
    class AlbumMaker < Phlex::HTML
      KEYS = Triptych::AlbumVariant::KEYS

      def initialize(album:, works:, cohorts:, report:, token:, error: nil)
        @album = album
        @works = works
        @cohorts = cohorts
        @report = report
        @token = token
        @error = error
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
        title { "Triptych — Album Maker" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        div(class: "maker") do
          header(class: "topbar") do
            h1 { @album ? "Album Maker — #{@album.title}" : "Album Maker — New" }
            nav do
              a(href: "/trip/albums") { "← Shelf" }
              a(href: "/trip/catalog") { "Catalog" }
            end
          end

          div(class: "flash alert") { @error } if @error

          form(method: "post", action: form_action) do
            input(type: "hidden", name: "_method", value: "patch") if @album
            input(type: "hidden", name: "authenticity_token", value: @token)

            section(class: "maker-section") do
              label(class: "section-label", for: "album-title") { "Album title" }
              input(id: "album-title", class: "input wide", type: "text", name: "album[title]",
                    value: @album&.title, placeholder: "e.g. Night Drive Vol. 1", required: true)
            end

            section(class: "maker-section") do
              h3 { "Tracks" }
              p(class: "hint") do
                raw(Phlex::SGML::SafeValue.new(
                  "Number the works to set the running order — blank skips the work. " \
                  "Base override pins the take when a variant's cohort has no cover " \
                  "(fallback chain: cohort cover → base override → first ready take)."
                ))
              end
              div(class: "work-rows") do
                @works.each { |work| render_work_row(work) }
              end
            end

            section(class: "maker-section") do
              h3 { "Variants" }
              p(class: "hint") { "Three parallel listens, keyed 1 / 2 / 3 on the stage. Map each to a style cohort and give it a name." }
              div(class: "variant-rows") do
                KEYS.each { |key| render_variant_row(key) }
              end
            end

            div(class: "submit-row") do
              button(type: "submit", class: "btn primary") { submit_label }
              a(href: "/trip/albums", class: "btn") { "Cancel" }
            end
          end

          render_report if @report
        end
      end

      def render_work_row(work)
        div(class: "work-row") do
          position_input(work)
          div(class: "work-info") do
            span(class: "work-title") { work[:title] }
            span(class: "work-meta") { "#{work[:ready_covers]} ready cover#{work[:ready_covers] == 1 ? '' : 's'} · #{work[:cohorts]} cohort#{work[:cohorts] == 1 ? '' : 's'}" }
          end
          override_select(work)
        end
      end

      def position_input(work)
        position = track_for(work[:id])&.position
        input(class: "pos-input", type: "number", min: 1, step: 1,
              name: "positions[#{work[:id]}]", value: position)
      end

      def override_select(work)
        selected_id = track_for(work[:id])&.base_take_id
        select(class: "override-select", name: "overrides[#{work[:id]}]") do
          option(value: "", selected: selected_id.nil?) { "auto — no override" }
          work[:takes].each do |take|
            cohort_label = take[:cohort] ? " · #{take[:cohort]}" : ""
            option(value: take[:id], selected: selected_id == take[:id]) { "take ##{take[:id]}#{cohort_label}" }
          end
        end
      end

      def render_variant_row(key)
        variant = @album&.variants&.find { |v| v.key == key }
        div(class: "variant-row") do
          span(class: "variant-key") { key }
          input(class: "input name-input", type: "text", name: "variants[#{key}][name]",
                value: variant&.name, placeholder: "e.g. #{key} — Neon Lounge", required: true)
          select(class: "cohort-select", name: "variants[#{key}][style_cohort_id]") do
            option(value: "", selected: variant.nil?) { "— pick a cohort —" }
            @cohorts.each do |cohort|
              option(value: cohort[:id], selected: variant&.style_cohort_id == cohort[:id]) do
                "#{cohort[:slug]} — #{cohort[:name]}"
              end
            end
          end
        end
      end

      def render_report
        section(class: "maker-section report") do
          h3 { "Resolution report" }
          p(class: "hint") { "What each track × variant resolves to right now. cohort match · fallback (goes flat) · missing." }
          div(class: "badge-grid") do
            @report[:tracks].each do |track|
              div(class: "badge-row") do
                span(class: "badge-track") { "#{track[:position]}. #{track[:work_slug]}" }
                KEYS.each do |key|
                  v = track[:variants][key] || {}
                  span(class: "badge #{v[:status]}") { "#{key}: #{v[:status]} · #{v[:reason]}" }
                end
              end
            end
          end
        end
      end

      def form_action
        @album ? "/trip/albums/#{@album.id}" : "/trip/albums"
      end

      def submit_label
        @album ? "Save changes" : "Create album"
      end

      def track_for(work_id)
        @album ? @album.tracks.detect { |t| t.work_id == work_id } : nil
      end

      def css
        <<~CSS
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
            --cyc-white-dim: rgba(232, 244, 255, 0.42);
            --cyc-night: linear-gradient(to top, #04040a 0%, #060714 100%);
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-mono: 'IBM Plex Mono', ui-monospace, 'SF Mono', monospace;
            --text-display: clamp(1.75rem, 5vw, 2.125rem);
            --text-cue: 0.75rem;
            --text-data: 0.6875rem;
            --text-micro: 0.625rem;
            --cyc-space-xs: 4px;
            --cyc-space-sm: 8px;
            --cyc-space-md: 16px;
            --cyc-space-lg: 24px;
            --cyc-space-xl: 40px;
            --cyc-ease: cubic-bezier(0.4, 0, 0.2, 1);
            --cyc-duration: 600ms;
            --cyc-duration-fast: 200ms;
          }
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: var(--font-mono); background: var(--cyc-night); color: var(--cyc-white); font-size: var(--text-data); line-height: 1.5; min-height: 100vh; }
          .maker { min-height: 100vh; padding: var(--cyc-space-xl); max-width: 880px; margin: 0 auto; }

          .topbar { display: flex; justify-content: space-between; align-items: baseline; gap: var(--cyc-space-lg); padding-bottom: var(--cyc-space-lg); border-bottom: 1px solid var(--cyc-white-dim); margin-bottom: var(--cyc-space-xl); }
          h1 { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.14em; text-transform: uppercase; }
          nav { display: flex; gap: var(--cyc-space-md); }
          nav a { color: var(--cyc-white-dim); text-decoration: none; font-size: var(--text-cue); text-transform: uppercase; letter-spacing: 0.12em; transition: color var(--cyc-duration-fast) var(--cyc-ease); }
          nav a:hover { color: var(--amber); }

          .flash { padding: var(--cyc-space-sm) var(--cyc-space-md); margin-bottom: var(--cyc-space-md); font-size: var(--text-cue); border: 1px solid; }
          .flash.alert { color: var(--rose-light); border-color: var(--rose); background: var(--rose-deep); }

          .maker-section { border: 1px solid var(--cyc-white-dim); padding: var(--cyc-space-md) var(--cyc-space-lg); margin-bottom: var(--cyc-space-md); background: rgba(232, 244, 255, 0.03); }
          .section-label, .maker-section h3 { display: block; font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-sm); }
          .hint { color: var(--cyc-white-dim); font-size: var(--text-micro); margin-bottom: var(--cyc-space-md); }

          .input, select { background: rgba(232, 244, 255, 0.06); border: 1px solid var(--cyc-white-dim); color: var(--cyc-white); font-family: var(--font-mono); font-size: var(--text-data); padding: var(--cyc-space-xs) var(--cyc-space-sm); }
          .input:focus, select:focus { outline: none; border-color: var(--amber); }
          .input.wide { width: 100%; max-width: 420px; }

          .work-rows { display: flex; flex-direction: column; gap: var(--cyc-space-xs); }
          .work-row { display: grid; grid-template-columns: 64px 1fr 220px; gap: var(--cyc-space-sm); align-items: center; padding: var(--cyc-space-xs) 0; border-bottom: 1px solid rgba(232, 244, 255, 0.12); }
          .work-row:last-child { border-bottom: none; }
          .pos-input { width: 100%; background: rgba(232, 244, 255, 0.06); border: 1px solid var(--cyc-white-dim); color: var(--amber); font-family: var(--font-mono); font-size: var(--text-data); padding: var(--cyc-space-xs) var(--cyc-space-sm); }
          .pos-input:focus { outline: none; border-color: var(--amber); }
          .work-info { display: flex; flex-direction: column; }
          .work-title { color: var(--cyc-white); font-size: var(--text-cue); }
          .work-meta { color: var(--cyc-white-dim); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; }
          .override-select { width: 100%; }

          .variant-rows { display: flex; flex-direction: column; gap: var(--cyc-space-sm); }
          .variant-row { display: grid; grid-template-columns: 32px 1fr 220px; gap: var(--cyc-space-sm); align-items: center; }
          .variant-key { font-family: var(--font-display); font-size: 1.25rem; color: var(--cobalt-light); text-align: center; }
          .cohort-select { width: 100%; }

          .submit-row { display: flex; gap: var(--cyc-space-sm); margin-top: var(--cyc-space-md); }
          .btn { font-family: var(--font-mono); font-size: var(--text-cue); text-transform: uppercase; letter-spacing: 0.12em; background: transparent; color: var(--cyc-white-dim); border: 1px solid var(--cyc-white-dim); padding: var(--cyc-space-xs) var(--cyc-space-lg); cursor: pointer; text-decoration: none; transition: all var(--cyc-duration-fast) var(--cyc-ease); }
          .btn:hover { color: var(--cyc-white); border-color: var(--cyc-white); }
          .btn.primary { color: var(--amber); border-color: var(--amber-dim); }
          .btn.primary:hover { border-color: var(--amber); }

          .report .badge-grid { display: flex; flex-direction: column; gap: var(--cyc-space-xs); }
          .badge-row { display: grid; grid-template-columns: 160px 1fr 1fr 1fr; gap: var(--cyc-space-sm); align-items: center; }
          .badge-track { color: var(--cyc-white); font-size: var(--text-micro); }
          .badge { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.08em; border: 1px solid; padding: 2px var(--cyc-space-sm); text-align: center; }
          .badge.matched { color: var(--cyc-white); border-color: var(--cobalt-light); background: var(--cobalt-deep); }
          .badge.fallback { color: var(--rose-light); border-color: var(--rose); background: var(--rose-deep); }
          .badge.missing { color: var(--amber); border-color: var(--amber-dim); background: rgba(255, 180, 94, 0.08); }

          @media (max-width: 720px) {
            .work-row { grid-template-columns: 56px 1fr; }
            .override-select { grid-column: 1 / -1; }
            .variant-row { grid-template-columns: 32px 1fr; }
            .cohort-select { grid-column: 1 / -1; }
            .badge-row { grid-template-columns: 1fr; }
          }
        CSS
      end
    end
  end
end
