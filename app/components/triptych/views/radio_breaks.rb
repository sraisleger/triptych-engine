# frozen_string_literal: true

module Triptych
  module Views
    # RadioBreaks — the break library (spec v0.3 phase B1). Lists every break
    # with status transitions, plus a create/edit form. Hand-made breaks only;
    # generation arrives in B2. Tombstone-adjacent brass-on-dark styling.
    class RadioBreaks < Triptych::ApplicationComponent
      KINDS = Triptych::Radio::Break::KINDS
      PLACEMENTS = Triptych::Radio::Break::PLACEMENTS

      def initialize(breaks:, lanes:, song_keys:, items_by_lane:, generator_model:, token:, notice: nil)
        @breaks = breaks
        @lanes = lanes
        @song_keys = song_keys
        @notice = notice
        @token = token
        @items_by_lane = items_by_lane
        @generator_model = generator_model
      end

      def view_template
        doctype
        html(lang: "en") do
          head do
            title { "Break Library — Triptych Wireless" }
            meta(charset: "utf-8")
            meta(name: "viewport", content: "width=device-width, initial-scale=1")
            link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Cinzel:wght@400;600;700&family=IBM+Plex+Mono:wght@400;500&display=swap")
            style { plain(css) }
          end
          body do
            div(class: "page") do
              div(class: "head") do
                h1 { "Break Library" }
                nav do
                  a(href: "/trip/radio") { "◂ wireless" }
                  a(href: "/trip/playlists") { "arranger" }
                end
              end

              if @notice.present?
                div(class: "notice") { @notice }
              end

              render_form
              render_generate_form

              h2 { "#{@breaks.size} breaks" }
              div(class: "list") do
                @breaks.each { |brk| render_row(brk) }
                if @breaks.empty?
                  div(class: "empty") { "no breaks yet — hand-make the first one above" }
                end
              end
            end
          end
        end
      end

      private

      def render_form
        form(action: "/trip/radio/breaks", method: "post", enctype: "multipart/form-data", class: "brk-form") do
          input(type: "hidden", name: "authenticity_token", value: @token)
          div(class: "row") do
            input(type: "text", name: "name", placeholder: "name (e.g. Whiskey Sour intro — Night Owl)", required: true)
            select(name: "kind") do
              KINDS.each { |k| option(value: k) { k.tr("_", " ") } }
            end
            select(name: "placement") do
              PLACEMENTS.each { |p| option(value: p, selected: p == "floating") { p } }
            end
          end
          div(class: "row") do
            select(name: "song_key") do
              option(value: "") { "— floating (no song) —" }
              @song_keys.each do |key, title|
                option(value: key) { "#{title} (#{key})" }
              end
            end
            select(name: "lane_id") do
              option(value: "") { "— shared across channels —" }
              @lanes.each do |lane|
                option(value: lane.id) { lane.name }
              end
            end
            input(type: "number", name: "duration_sec", placeholder: "sec", step: "0.1", min: "0", class: "dur")
          end
          textarea(name: "script", placeholder: "script text (spoken word, station copy…)", rows: 3)
          div(class: "row") do
            input(type: "file", name: "audio", accept: "audio/*")
            button(type: "submit", class: "save") { "draft break" }
          end
        end
      end

      def render_generate_form
        div(class: "gen-box") do
          h2 { "generate a draft" }
          div(class: "gen-note") { "model: #{@generator_model} — drafts never air until you approve them" }
          form(action: "/trip/radio/breaks/generate", method: "post", class: "brk-form") do
            input(type: "hidden", name: "authenticity_token", value: @token)
            div(class: "row") do
              select(name: "lane_id", required: true) do
                @lanes.each do |lane|
                  option(value: lane.id) { lane.name }
                end
              end
              select(name: "kind") do
                KINDS.each { |k| option(value: k, selected: k == "dj_intro") { k.tr("_", " ") } }
              end
            end
            div(class: "row") do
              select(name: "item_id") do
                option(value: "") { "— station color (no specific song) —" }
                @items_by_lane.each do |_lane_id, items|
                  items.each do |id, title|
                    option(value: id) { title }
                  end
                end
              end
              button(type: "submit", class: "save") { "write draft" }
            end
          end
        end
      end

      def render_row(brk)
        div(class: "brk #{brk.status}") do
          div(class: "brk-main") do
            div(class: "brk-title") do
              strong { brk.name }
              span(class: "badge kind") { brk.kind.tr("_", " ") }
              span(class: "badge") { brk.placement }
              span(class: "badge status #{brk.status}") { brk.status }
            end
            div(class: "brk-meta") do
              parts = []
              parts << "song: #{brk.song_key}" if brk.song_key.present?
              parts << "channel: #{brk.lane&.name || 'shared'}"
              parts << (brk.voiced? ? "voiced #{brk.duration_sec || '?'}s" : "unvoiced")
              parts << "src: #{brk.source}"
              plain parts.join(" · ")
            end
            form(action: "/trip/radio/breaks/#{brk.id}", method: "post", class: "edit-form") do
              input(type: "hidden", name: "authenticity_token", value: @token)
              input(type: "hidden", name: "_method", value: "patch")
              input(type: "hidden", name: "name", value: brk.name)
              input(type: "hidden", name: "kind", value: brk.kind)
              input(type: "hidden", name: "placement", value: brk.placement)
              input(type: "hidden", name: "song_key", value: brk.song_key)
              textarea(name: "script", rows: 3, placeholder: "script text…") { brk.content.to_s }
              div(class: "row") do
                button(type: "submit", class: "act") { "save script" }
                span(class: "prov") { provenance(brk) }
              end
            end
            if brk.stream_url
              audio(controls: true, src: brk.stream_url, class: "preview")
            end
          end
          div(class: "brk-actions") do
            status_button(brk, "approve", "✓ approve") if brk.status == "draft"
            voice_button(brk) if brk.status == "approved"
            status_button(brk, "redraft", "↺ redraft") if brk.status != "draft"
            status_button(brk, "retire", "✕ retire") if brk.status == "approved"
            form(action: "/trip/radio/breaks/#{brk.id}", method: "post", class: "inline",
                 data_turbo_confirm: "delete this break?") do
              input(type: "hidden", name: "authenticity_token", value: @token)
              input(type: "hidden", name: "_method", value: "delete")
              button(type: "submit", class: "act danger") { "delete" }
            end
          end
        end
      end

      def provenance(brk)
        return "hand-made" if brk.source == "hand"

        bits = ["generated"]
        bits << brk.data_hash["model"] if brk.data_hash["model"].present?
        bits << "persona ##{brk.persona_id}" if brk.persona_id.present?
        bits.join(" · ")
      end

      def voice_button(brk)
        label = brk.voiced? ? "↻ re-voice" : "◉ voice"
        form(action: "/trip/radio/breaks/#{brk.id}/voice", method: "post", class: "inline") do
          input(type: "hidden", name: "authenticity_token", value: @token)
          button(type: "submit", class: "act") { label }
        end
      end

      def status_button(brk, commit, label)
        form(action: "/trip/radio/breaks/#{brk.id}", method: "post", class: "inline") do
          input(type: "hidden", name: "authenticity_token", value: @token)
          input(type: "hidden", name: "_method", value: "patch")
          button(type: "submit", name: "commit", value: commit, class: "act") { label }
        end
      end

      def css
        <<~CSS
          * { box-sizing: border-box; margin: 0; padding: 0; }
          body { background: #060a14; color: #d8c090; font-family: 'IBM Plex Mono', monospace; font-size: 13px; min-height: 100vh; }
          .page { max-width: 860px; margin: 0 auto; padding: 28px 16px 60px; }
          .head { display: flex; justify-content: space-between; align-items: baseline; margin-bottom: 18px; }
          h1 { font-family: 'Cinzel', serif; font-size: 1.4rem; color: #c9a24b; letter-spacing: 0.08em; }
          h2 { font-family: 'Cinzel', serif; font-size: 0.95rem; color: #8f6f31; margin: 22px 0 10px; letter-spacing: 0.1em; }
          nav a { color: rgba(232,244,255,0.4); font-size: 11px; text-decoration: none; margin-left: 14px; }
          nav a:hover { color: rgba(232,244,255,0.8); }
          .notice { padding: 8px 14px; border: 1px solid #8f6f31; border-radius: 4px; margin-bottom: 14px; color: #ffe9b0; font-size: 12px; }
          .brk-form { border: 1px solid #4a3a28; border-radius: 8px; padding: 14px; background: linear-gradient(180deg, #1a120a, #0d0804); display: flex; flex-direction: column; gap: 10px; }
          .row { display: flex; gap: 8px; flex-wrap: wrap; }
          input[type=text], input[type=number], select, textarea { background: #150d06; color: #e8d5a8; border: 1px solid #4a3a28; border-radius: 4px; padding: 7px 9px; font-family: inherit; font-size: 12px; flex: 1; min-width: 0; }
          input[type=file] { color: #8f6f31; font-size: 11px; flex: 1; }
          .dur { max-width: 70px; }
          textarea { width: 100%; resize: vertical; }
          .save { background: linear-gradient(180deg, #5a3a1c, #33200e); color: #ffe9b0; border: 1px solid #c9a24b; border-radius: 6px; padding: 8px 18px; font-family: 'Cinzel', serif; font-size: 11px; letter-spacing: 0.1em; text-transform: uppercase; cursor: pointer; }
          .list { display: flex; flex-direction: column; gap: 10px; }
          .brk { display: flex; justify-content: space-between; gap: 12px; border: 1px solid #332412; border-radius: 8px; padding: 12px 14px; background: #0d0a06; }
          .brk.retired { opacity: 0.45; }
          .brk-title { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; margin-bottom: 4px; }
          .brk-title strong { color: #e8d5a8; font-weight: 500; }
          .badge { font-size: 9px; padding: 2px 7px; border-radius: 10px; border: 1px solid #4a3a28; color: #8f6f31; text-transform: uppercase; letter-spacing: 0.06em; }
          .badge.kind { color: #c9a24b; border-color: #8f6f31; }
          .badge.status.approved { color: #9fd48f; border-color: #4a7a3a; }
          .badge.status.draft { color: #d4c48f; border-color: #7a6a3a; }
          .badge.status.retired { color: #888; }
          .brk-meta { font-size: 11px; color: #8f6f31; margin-bottom: 6px; }
          details { margin: 6px 0; }
          summary { cursor: pointer; color: #8f6f31; font-size: 11px; }
          pre { white-space: pre-wrap; font-size: 11px; color: #b8a37c; padding: 8px; background: #060403; border-radius: 4px; margin-top: 6px; max-height: 200px; overflow-y: auto; }
          audio.preview { width: 100%; height: 28px; margin-top: 8px; }
          .brk-actions { display: flex; flex-direction: column; gap: 6px; flex-shrink: 0; }
          form.inline { display: inline; }
          .act { background: none; border: 1px solid #4a3a28; color: #b8a37c; border-radius: 4px; padding: 4px 10px; font-size: 10px; cursor: pointer; font-family: inherit; }
          .act:hover { border-color: #c9a24b; color: #ffe9b0; }
          .act.danger:hover { border-color: #a05038; color: #e8a090; }
          .gen-box { margin-top: 18px; }
          .gen-note { font-size: 10px; color: #8f6f31; margin-bottom: 8px; }
          .edit-form textarea { margin: 6px 0; }
          .prov { font-size: 10px; color: #6f5a35; align-self: center; margin-left: 8px; }
          .empty { padding: 30px; text-align: center; color: #8f6f31; font-style: italic; }
        CSS
      end
    end
  end
end
