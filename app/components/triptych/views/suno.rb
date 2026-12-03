module Triptych
  module Views
    # Liked-song operations checklist: which liked songs are unlocked,
    # downloaded into catalog.db, and split into stems — plus genre
    # coverage and lyric-stage signals.
    class Suno < Phlex::HTML
      def initialize(report:)
        @report = report
        @stats = report[:stats]
        @rows = report[:rows]
        @scope = report[:scope]
        @genres = report[:genres]
        @diff = report[:diff]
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
        title { "Triptych — Suno Library" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        header(class: "topbar") do
          h1 { "Suno — Liked Library" }
          nav do
            a(href: "/trip/suno") { "Checklist" }
            a(href: "/trip/suno/playlists") { "Playlists" }
            a(href: "/trip/catalog") { "Catalog" }
            a(href: "/trip/albums") { "Albums" }
          end
        end

        render_diff_banner if @diff

        div(class: "stats-bar") do
          chip("Liked songs", @stats[:liked_songs])
          chip("Liked clips", @stats[:liked_clips])
          chip("Unlocked", "#{@stats[:unlocked_songs]}/#{@stats[:liked_songs]}", "pending")
          chip("Downloaded", @stats[:downloaded], "ready")
          chip("Stem'd", @stats[:stemmed], "ready")
          chip("Instrumentals", @stats[:instrumentals])
          chip("Playlists", @stats[:playlist_count])
          chip("Snapshots", @report[:snapshots])
        end

        div(class: "cards") do
          card("Need unlock", @stats[:need_unlock], "liked songs not yet download-unlocked", "amber")
          card("Unlocked, no DL", @stats[:missing_download], "unlocked but not yet in catalog.db", "amber")
          card("DL, no stems", @stats[:missing_stems], "in catalog without stems", "blue")
          card("Fully processed", @stats[:stemmed], "downloaded + stems on disk")
        end

        div(class: "layout") do
          div(class: "main") do
            div(class: "filters") do
              tab("All", "all", @stats[:liked_songs])
              tab("Need unlock", "need_unlock", @stats[:need_unlock])
              tab("Unlocked", "unlocked", @stats[:unlocked_songs])
              tab("DL pending", "missing_download", @stats[:missing_download])
              tab("No stems", "missing_stems", @stats[:missing_stems])
              tab("Stemmed", "stemmed", @stats[:stemmed])
              tab("Instr.", "instrumentals", @stats[:instrumentals])
            end

            table(class: "catalog-table") do
              thead do
                tr do
                  %w[Song Vers Liked Unlock DL Stems Lyrics Genres Model].each { |h| th { h } }
                end
              end
              tbody { @rows.each { |row| song_row(row) } }
            end
          end

          aside(class: "side") do
            h3 { "Genre coverage (liked songs)" }
            max = @genres.values.max || 1
            @genres.first(24).each do |tag, n|
              div(class: "genre-row") do
                span(class: "genre-tag") { tag }
                div(class: "genre-bar") { div(class: "genre-fill", style: "width: #{(n * 100.0 / max).round(1)}%") }
                span(class: "genre-n") { n.to_s }
              end
            end
          end
        end

        footer(class: "foot") do
          plain "#{@rows.size} of #{@report[:total]} liked songs"
          plain " — #{@report[:meta][:clip_count]} clips in export #{@report[:meta][:exported_at]}"
          plain " — DL/Stems reflect catalog.db (suno_id + stem lineage)"
        end
      end

      def song_row(row)
        tr(class: "work-row") do
          td do
            a(href: "/trip/suno/clips.json?song=#{url_encode(row[:display])}&liked=1", title: row[:song]) { row[:display] }
          end
          td { row[:versions].size.to_s }
          td { "#{row[:liked_count]}/#{row[:versions].size}" }
          td { check(row[:unlocked_count].positive?, "#{row[:unlocked_count]} unlocked") }
          td { check(row[:downloaded], "in catalog.db") }
          td { check(row[:stemmed], "stems in catalog.db") }
          td { lyrics_cell(row) }
          td(class: "genres") { row[:genres].first(3).join(", ") }
          td { row[:model].to_s }
        end
      end

      def lyrics_cell(row)
        return span(class: "dim") { "instr." } if row[:instrumental]
        parts = []
        parts << "#{row[:lyric_versions]}v" if row[:lyric_versions].positive?
        parts << "rev" if row[:lyrics_revised]
        parts.empty? ? span(class: "dim") { "—" } : plain(parts.join(" "))
      end

      def render_diff_banner
        d = @diff
        div(class: "diff-banner") do
          strong { "Since export #{d[:since]}:" }
          plain " +#{d[:liked_added].size} liked"
          plain " −#{d[:liked_removed].size} unliked"
          plain " +#{d[:unlocked_added].size} unlocked"
          if d[:playlist_changes].any?
            plain " — #{d[:playlist_changes].size} playlist(s) changed"
            a(href: "/trip/suno/playlists") { " → view" }
          end
        end
      end

      def check(ok, title_text)
        span(class: ok ? "ck ok" : "ck no", title: title_text) { ok ? "✓" : "·" }
      end

      def url_encode(s) = s.gsub(" ", "%20").gsub("&", "%26").gsub("'", "%27").gsub("?", "%3F")

      def chip(label, value, klass = nil)
        span(class: "chip #{klass}") { "#{label}: #{value}" }
      end

      def card(label, value, note, tone = nil)
        div(class: "card #{tone}") do
          div(class: "label") { label }
          div(class: "value") { value.to_s }
          div(class: "note") { note }
        end
      end

      def tab(label, scope, count)
        active = @scope == scope
        a(href: "/trip/suno?scope=#{scope}", class: active ? "filter active" : "filter") do
          "#{label} (#{count})"
        end
      end

      def css
        <<~CSS
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'IBM Plex Mono', ui-monospace, monospace; background: #04040a; color: #e8f4ff; font-size: 0.6875rem; line-height: 1.5; }
          .topbar { display: flex; align-items: center; gap: 16px; padding: 12px 24px; }
          .topbar h1 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: 0.75rem; letter-spacing: 0.24em; text-transform: uppercase; }
          .topbar nav a { color: #3d5290; text-decoration: none; margin-right: 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .topbar nav a:hover { color: #ffb45e; }
          .diff-banner { margin: 0 24px 8px; padding: 8px 12px; border: 1px solid rgba(255,180,94,0.35); color: #ffb45e; }
          .diff-banner a { color: #7fa8ff; }
          .stats-bar { display: flex; gap: 8px; padding: 12px 24px; flex-wrap: wrap; }
          .chip { padding: 4px 10px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.1em; color: rgba(232,244,255,0.4); }
          .chip.ready { color: #e8f4ff; }
          .chip.pending { color: #ffb45e; }
          .cards { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 8px; padding: 8px 24px 12px; }
          .card { border: 1px solid rgba(232,244,255,0.12); padding: 10px 12px; }
          .card .label { font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.4); }
          .card .value { font-size: 1.25rem; font-weight: 600; color: #e8f4ff; margin: 2px 0; }
          .card.amber .value { color: #ffb45e; }
          .card.blue .value { color: #7fa8ff; }
          .card .note { font-size: 0.625rem; color: rgba(232,244,255,0.4); }
          .layout { display: grid; grid-template-columns: 1fr 260px; gap: 0; }
          .side { padding: 16px 24px 24px 8px; border-left: 1px solid rgba(232,244,255,0.08); }
          .side h3 { font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.4); margin-bottom: 10px; }
          .genre-row { display: grid; grid-template-columns: 1fr 90px 22px; gap: 6px; align-items: center; padding: 2px 0; }
          .genre-tag { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; color: rgba(232,244,255,0.75); }
          .genre-bar { height: 8px; background: rgba(232,244,255,0.07); }
          .genre-fill { height: 100%; background: #3d5290; }
          .genre-n { text-align: right; color: rgba(232,244,255,0.4); }
          .filters { display: flex; gap: 4px; padding: 8px 0 8px 24px; flex-wrap: wrap; }
          .filter { padding: 4px 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; text-decoration: none; color: rgba(232,244,255,0.12); }
          .filter.active { color: #ffb45e; }
          .filter:hover { color: #e8f4ff; }
          .catalog-table { width: 100%; border-collapse: collapse; }
          .catalog-table th { text-align: left; padding: 8px 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.12); border-bottom: 1px solid rgba(232,244,255,0.12); }
          .catalog-table td { padding: 6px 12px; border-bottom: 1px solid rgba(232,244,255,0.06); font-variant-numeric: tabular-nums; }
          .catalog-table td.genres { white-space: normal; color: rgba(232,244,255,0.55); max-width: 260px; }
          .catalog-table tr:hover { background: rgba(16,26,60,0.3); }
          .work-row a { color: #e8f4ff; text-decoration: none; }
          .work-row a:hover { color: #ffb45e; }
          .ck.ok { color: #7fd4a8; font-weight: 600; }
          .ck.no { color: rgba(232,244,255,0.15); }
          .dim { color: rgba(232,244,255,0.4); }
          .foot { padding: 12px 24px 24px; font-size: 0.625rem; color: rgba(232,244,255,0.3); }
        CSS
      end
    end
  end
end
