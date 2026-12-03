module Triptych
  module Views
    # Playlist page: membership embedded in clip metadata + change diffs
    # between export snapshots. (Export carries playlist ids, not names —
    # rename support would need a real playlist export.)
    class SunoPlaylists < Phlex::HTML
      def initialize(report:)
        @playlists = report[:playlists]
        @diff = report[:diff]
        @snapshots = report[:snapshots]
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
        title { "Triptych — Suno Playlists" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        header(class: "topbar") do
          h1 { "Suno — Playlists" }
          nav do
            a(href: "/trip/suno") { "Checklist" }
            a(href: "/trip/suno/playlists") { "Playlists" }
            a(href: "/trip/catalog") { "Catalog" }
          end
        end

        div(class: "stats-bar") do
          span(class: "chip") { "Playlists: #{@playlists.size}" }
          span(class: "chip") { "Snapshots: #{@snapshots}" }
        end

        if @playlists.empty?
          div(class: "empty") do
            plain "No playlist data in this export — membership is only embedded in a handful of clips. "
            plain "Playlist names/contents beyond clip-embedded ids need a separate Suno playlists export."
          end
        end

        @playlists.each { |pl| playlist_card(pl) }

        if @diff && @diff[:playlist_changes].any?
          h3(class: "sect") { "Changes since #{@diff[:since]}" }
          @diff[:playlist_changes].each do |chg|
            div(class: "playlist") do
              div(class: "pl-head") { "playlist …#{chg[:playlist_id].to_s[-8, 8]}" }
              chg[:added_titles].each   { |t| div(class: "pl-add")    { "+ #{t || '(unknown clip)'}" } }
              chg[:removed_titles].each { |t| div(class: "pl-remove") { "− #{t || '(unknown clip)'}" } }
            end
          end
        end

        footer(class: "foot") do
          plain "Snapshots: POST /trip/suno/snapshot to record state — diffs compare exports over time."
        end
      end

      def playlist_card(pl)
        div(class: "playlist") do
          div(class: "pl-head") do
            strong { "playlist …#{pl[:id].to_s[-8, 8]}" }
            span(class: "dim") { " — #{pl[:clip_count]} clips (#{pl[:in_export]} in export, #{pl[:liked]} liked)" }
          end
          pl[:members].each do |m|
            div(class: "pl-member") do
              span(class: m[:liked] ? "liked" : "unliked") { m[:liked] ? "★" : "☆" }
              plain " #{m[:title]}"
            end
          end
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
          .stats-bar { display: flex; gap: 8px; padding: 12px 24px; }
          .chip { padding: 4px 10px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.1em; color: rgba(232,244,255,0.4); }
          .empty { margin: 16px 24px; padding: 16px; border: 1px dashed rgba(232,244,255,0.15); color: rgba(232,244,255,0.5); }
          .playlist { margin: 12px 24px; border: 1px solid rgba(232,244,255,0.12); }
          .pl-head { padding: 8px 12px; border-bottom: 1px solid rgba(232,244,255,0.08); }
          .pl-member { padding: 4px 12px; }
          .pl-add { padding: 4px 12px; color: #7fd4a8; }
          .pl-remove { padding: 4px 12px; color: #ff8a8a; text-decoration: line-through; }
          .liked { color: #ffb45e; }
          .unliked { color: rgba(232,244,255,0.25); }
          .dim { color: rgba(232,244,255,0.4); }
          .sect { margin: 20px 24px 0; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: #ffb45e; }
          .foot { padding: 12px 24px 24px; font-size: 0.625rem; color: rgba(232,244,255,0.3); }
        CSS
      end
    end
  end
end
