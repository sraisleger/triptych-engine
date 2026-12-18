# frozen_string_literal: true

module Triptych
  module Views
    # RadioBreaks — operational library for drafting, reviewing, approving,
    # voicing, and inspecting radio content. WritersRoom may author behind the
    # curtain, but this surface remains the control room for what is allowed
    # onto the wireless.
    class RadioBreaks < Triptych::ApplicationComponent
      KINDS = Triptych::Radio::Break::KINDS
      PLACEMENTS = Triptych::Radio::Break::PLACEMENTS

      def initialize(breaks:, lanes:, song_keys:, items_by_lane:, render_sources: [], generator_model:, token:, notice: nil)
        @breaks = breaks
        @lanes = lanes
        @song_keys = song_keys
        @notice = notice
        @token = token
        @items_by_lane = items_by_lane
        @render_sources = render_sources
        @generator_model = generator_model
      end

      def view_template
        doctype
        html(lang: "en") do
          head do
            title { "Break Library — Triptych Wireless" }
            meta(charset: "utf-8")
            meta(name: "viewport", content: "width=device-width, initial-scale=1")
            link(rel: "preconnect", href: "https://fonts.googleapis.com")
            link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
            link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600;700&display=swap")
            style { raw(Phlex::SGML::SafeValue.new(css)) }
          end
          body do
            div(class: "page") do
              render_header
              if @notice.present?
                div(class: "notice", role: "status") { @notice }
              end

              div(class: "workspace") do
                main(class: "workspace-main") do
                  render_summary
                  div(class: "composer-grid") do
                    render_generate_form
                    render_form
                  end
                  render_content_index
                end
                render_workflow_rail
              end
            end
          end
        end
      end

      private

      def render_header
        header(class: "head") do
          div do
            span(class: "kicker") { "Wireless operations" }
            h1 { "Break Library" }
            p(class: "lede") do
              "Generate station copy, review the script, approve it, voice it, then let the schedule carry it. Unvoiced breaks never occupy a broadcast slot."
            end
          end
          nav(class: "topnav", aria_label: "Triptych navigation") do
            a(href: "/trip/radio") { "Wireless" }
            a(href: "/trip/playlists") { "Arranger" }
            a(href: "/trip/hexagram") { "Hexagram" }
            a(href: "/trip/almanac") { "Almanac" }
          end
        end
      end

      def render_summary
        section(class: "state-strip", aria_label: "Content status summary") do
          summary_stat("drafts", counts_by_status["draft"].to_i, "review before anything airs")
          summary_stat("approved", counts_by_status["approved"].to_i, "eligible once voiced")
          summary_stat("voiced", @breaks.count(&:voiced?), "has playable audio")
          summary_stat("attention", approved_unvoiced.count, "approved but silent")
        end
      end

      def summary_stat(label, count, note)
        div(class: "stat #{label == 'attention' && count.positive? ? 'warn' : ''}") do
          strong { count.to_s }
          span { label }
          small { note }
        end
      end

      def render_generate_form
        section(class: "panel generate-panel", "aria-labelledby": "generate-heading") do
          span(class: "panel-label") { "Fastest path" }
          h2(id: "generate-heading") { "generate a draft" }
          p(class: "panel-copy") do
            "Choose a channel and kind. Simple drafts appear immediately; talk-shorts are queued as scene jobs. Nothing can air until approved and voiced."
          end
          div(class: "model-note") { "simple scripts · #{@generator_model} · talk-shorts · #{Triptych::Radio::Writers::TalkShort::DEFAULT_DIRECTOR_MODEL}" }
          form(action: "/trip/radio/breaks/generate", method: "post", class: "brk-form") do
            input(type: "hidden", name: "authenticity_token", value: @token)
            div(class: "form-grid two") do
              label(class: "field") do
                span { "Channel" }
                select(name: "lane_id", required: true) do
                  @lanes.each { |lane| option(value: lane.id) { lane.name } }
                end
              end
              label(class: "field") do
                span { "Break type" }
                select(name: "kind") do
                  KINDS.each { |k| option(value: k, selected: k == "dj_intro") { k.tr("_", " ") } }
                end
              end
            end
            label(class: "field") do
              span { "Attached song" }
              select(name: "item_id") do
                option(value: "") { "Station color — no specific song" }
                @items_by_lane.each do |_lane_id, items|
                  items.each { |id, title| option(value: id) { title } }
                end
              end
            end
            label(class: "field") do
              span { "Talk-short premise (optional)" }
              input(type: "text", name: "premise", placeholder: "leave blank for tarot/song-derived premise")
            end
            button(type: "submit", class: "save primary") { "Write draft" }
          end
        end
      end

      def render_form
        section(class: "panel manual-panel", "aria-labelledby": "manual-heading") do
          span(class: "panel-label") { "Manual entry" }
          h2(id: "manual-heading") { "Draft by hand" }
          p(class: "panel-copy") { "Use this for station copy you already have, or for uploading a finished audio take." }
          form(action: "/trip/radio/breaks", method: "post", enctype: "multipart/form-data", class: "brk-form") do
            input(type: "hidden", name: "authenticity_token", value: @token)
            div(class: "form-grid three") do
              label(class: "field wide") do
                span { "Name" }
                input(type: "text", name: "name", placeholder: "Whiskey Sour intro — Night Owl", required: true)
              end
              label(class: "field") do
                span { "Type" }
                select(name: "kind") do
                  KINDS.each { |k| option(value: k) { k.tr("_", " ") } }
                end
              end
              label(class: "field") do
                span { "Placement" }
                select(name: "placement") do
                  PLACEMENTS.each { |p| option(value: p, selected: p == "floating") { p } }
                end
              end
            end
            div(class: "form-grid three") do
              label(class: "field wide") do
                span { "Song" }
                select(name: "song_key") do
                  option(value: "") { "Floating — no song" }
                  @song_keys.each do |key, title|
                    option(value: key) { "#{title} (#{key})" }
                  end
                end
              end
              label(class: "field") do
                span { "Channel" }
                select(name: "lane_id") do
                  option(value: "") { "Shared" }
                  @lanes.each { |lane| option(value: lane.id) { lane.name } }
                end
              end
              label(class: "field") do
                span { "Duration" }
                input(type: "number", name: "duration_sec", placeholder: "sec", step: "0.1", min: "0")
              end
            end
            label(class: "field") do
              span { "Script" }
              textarea(name: "script", placeholder: "Spoken station copy…", rows: 5)
            end
            div(class: "file-row") do
              input(type: "file", name: "audio", accept: "audio/*")
              if @render_sources.any?
                label(class: "field") do
                  span { "…or an Audio Editor render" }
                  select(name: "audio_source_id") do
                    option(value: "") { "— pick a rendered track —" }
                    @render_sources.each do |src|
                      option(value: src.id) { "#{src.name} (#{src.duration_sec.to_f.round(1)}s #{src.frmt})" }
                    end
                  end
                end
              end
              button(type: "submit", class: "save") { "Draft break" }
            end
          end
        end
      end

      def render_workflow_rail
        aside(class: "workflow-rail", "aria-labelledby": "workflow-heading") do
          span(class: "panel-label") { "Operator flow" }
          h2(id: "workflow-heading") { "How a break reaches air" }
          ol(class: "steps") do
            li do
              strong { "Write" }
              span { "Generate with the model or draft by hand. New material always lands as a draft." }
            end
            li do
              strong { "Review" }
              span { "Read the script in the index below. Edit anything that sounds wrong before approval." }
            end
            li do
              strong { "Approve" }
              span { "Approval means the words are allowed on the station. It does not create audio." }
            end
            li do
              strong { "Voice" }
              span { "Use voice / re-voice on an approved break. Only voiced breaks enter the wireless schedule." }
            end
          end
          div(class: "rail-note") do
            strong { "Reading the index" }
            p { "Each row shows what the content is attached to: channel, song key, placement, source, and whether it has playable audio." }
          end
          div(class: "rail-note amber") do
            strong { "If a slot used to go quiet" }
            p { "That meant an approved break had no voice asset. Unvoiced breaks are now withheld from the schedule instead of creating dead air." }
          end
        end
      end

      def render_content_index
        section(class: "content-index", "aria-labelledby": "index-heading") do
          div(class: "section-head") do
            div do
              span(class: "panel-label") { "Generated content index" }
              h2(id: "index-heading") { "#{@breaks.size} breaks" }
            end
            span(class: "index-note") { "draft → approved → voiced → scheduled" }
          end

          if @breaks.empty?
            div(class: "empty") do
              strong { "no breaks yet." }
              p { "Generate a draft above, then review, approve, and voice it here." }
            end
          else
            render_group("Needs review", drafts, "Drafts are invisible to the wireless until approved.")
            render_group("Approved / voice queue", approved, "Approved copy still needs a voice asset before it can air.")
            render_group("Retired", retired, "Retired material is kept for reference but does not air.") if retired.any?
          end
        end
      end

      def render_group(title, rows, note)
        section(class: "break-group") do
          div(class: "group-head") do
            h3 { "#{title} · #{rows.size}" }
            span { note }
          end
          div(class: "list") do
            rows.each { |brk| render_row(brk) }
          end
        end
      end

      def render_row(brk)
        article(class: "brk #{brk.status}") do
          div(class: "brk-main") do
            div(class: "brk-title") do
              strong { display_name(brk) }
              span(class: "badge kind") { brk.kind.tr("_", " ") }
              span(class: "badge") { brk.placement }
              span(class: "badge status #{brk.status}") { brk.status }
              span(class: "badge air #{air_state_class(brk)}") { air_state(brk) }
            end
            dl(class: "attachment-grid") do
              attachment("channel", brk.lane&.name || "shared")
              attachment("song", brk.song_key.presence || "floating")
              attachment("audio", brk.voiced? ? "voiced #{brk.duration_sec || '?'}s" : "no voice asset")
              attachment("source", brk.source)
              attachment("scene cost", scene_cost_label(brk))
            end
            form(action: "/trip/radio/breaks/#{brk.id}", method: "post", class: "edit-form") do
              input(type: "hidden", name: "authenticity_token", value: @token)
              input(type: "hidden", name: "_method", value: "patch")
              input(type: "hidden", name: "name", value: display_name(brk))
              input(type: "hidden", name: "kind", value: brk.kind)
              input(type: "hidden", name: "placement", value: brk.placement)
              input(type: "hidden", name: "song_key", value: brk.song_key)
              label(class: "field script-field") do
                span { "Script" }
                textarea(name: "script", rows: 5, placeholder: "script text…") { brk.content.to_s }
              end
              div(class: "edit-row") do
                button(type: "submit", class: "act save-script") { "Save script" }
                span(class: "prov") { provenance(brk) }
                unless brk.voiced? || @render_sources.empty?
                  label(class: "field attach-render") do
                    span { "Attach render" }
                    select(name: "audio_source_id") do
                      option(value: "") { "—" }
                      @render_sources.each do |src|
                        option(value: src.id) { "#{src.name} (#{src.duration_sec.to_f.round(1)}s)" }
                      end
                    end
                  end
                end
              end
            end
            if brk.stream_url
              audio(controls: true, src: brk.stream_url, class: "preview")
            end
          end
          div(class: "brk-actions") do
            status_button(brk, "approve", "Approve") if brk.status == "draft"
            voice_button(brk) if brk.status == "approved"
            status_button(brk, "redraft", "Redraft") if brk.status != "draft"
            status_button(brk, "retire", "Retire") if brk.status == "approved"
            form(action: "/trip/radio/breaks/#{brk.id}", method: "post", class: "inline",
                 data_turbo_confirm: "delete this break?") do
              input(type: "hidden", name: "authenticity_token", value: @token)
              input(type: "hidden", name: "_method", value: "delete")
              button(type: "submit", class: "act danger") { "Delete" }
            end
          end
        end
      end

      def attachment(term, value)
        div do
          dt { term }
          dd { value }
        end
      end

      def counts_by_status
        @counts_by_status ||= @breaks.group_by(&:status).transform_values(&:size)
      end

      def drafts
        @breaks.select { |brk| brk.status == "draft" }
      end

      def approved
        @breaks.select { |brk| brk.status == "approved" }
      end

      def retired
        @breaks.select { |brk| brk.status == "retired" }
      end

      def approved_unvoiced
        approved.reject(&:voiced?)
      end

      def display_name(brk)
        brk.name.presence || "#{brk.kind.tr('_', ' ')} · #{brk.created_at&.strftime('%b %-d %H:%M') || 'untitled'}"
      end

      def air_state(brk)
        return "not scheduled" if brk.status == "draft"
        return "retired" if brk.status == "retired"
        return "needs voice" unless brk.voiced?

        "ready to air"
      end

      def air_state_class(brk)
        return "ready" if brk.status == "approved" && brk.voiced?
        return "warning" if brk.status == "approved" && !brk.voiced?

        "muted"
      end

      def scene_cost_label(brk)
        return "—" unless brk.data_hash.key?("scene_cost")

        cost = Kernel.format("$%.4f", brk.data_hash["scene_cost"].to_f)
        calls = brk.data_hash["scene_llm_calls"].to_i
        "#{cost} · #{calls} calls"
      end

      def provenance(brk)
        return "hand-made" if brk.source == "hand"

        bits = ["generated"]
        bits << brk.data_hash["model"] if brk.data_hash["model"].present?
        bits << "persona ##{brk.persona_id}" if brk.persona_id.present?
        bits << "scene ##{brk.wr_scene_id}" if brk.wr_scene_id.present?
        bits.join(" · ")
      end

      def voice_button(brk)
        label = brk.voiced? ? "Re-voice" : "Voice"
        form(action: "/trip/radio/breaks/#{brk.id}/voice", method: "post", class: "inline") do
          input(type: "hidden", name: "authenticity_token", value: @token)
          button(type: "submit", class: "act voice-act") { label }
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
          :root {
            --cyc-black: #04040a;
            --cyc-black-2: #080914;
            --cobalt-deep: #101a3c;
            --cobalt: #2a3a6f;
            --cobalt-soft: #7387d8;
            --rose: #e08aa5;
            --rose-deep: #5b2c46;
            --amber: #ffb45e;
            --amber-ink: #140d09;
            --cyc-white: #e8f4ff;
            --text-soft: rgba(232,244,255,.72);
            --text-faint: rgba(232,244,255,.48);
            --line: rgba(115,135,216,.22);
            --panel: rgba(8,9,20,.72);
            --panel-strong: rgba(16,26,60,.48);
          }
          * { box-sizing: border-box; margin: 0; padding: 0; }
          body {
            min-height: 100vh;
            color: var(--cyc-white);
            background:
              radial-gradient(circle at 88% 4%, rgba(224,138,165,.14), transparent 32%),
              linear-gradient(180deg, #04040a 0%, #060714 54%, #101a3c 130%);
            font-family: "IBM Plex Mono", ui-monospace, monospace;
            font-size: 14px;
            font-variant-numeric: tabular-nums;
          }
          a { color: inherit; }
          .page { width: min(1480px, calc(100% - 32px)); margin: 0 auto; padding: 22px 0 64px; }
          .head { display: flex; justify-content: space-between; gap: 32px; align-items: end; padding: 12px 0 26px; border-bottom: 1px solid var(--line); }
          .kicker, .panel-label { display: block; color: var(--amber); font-size: .68rem; font-weight: 700; letter-spacing: .16em; text-transform: uppercase; margin-bottom: 7px; }
          h1 { font-family: "Saira Stencil One", Impact, sans-serif; font-size: clamp(2rem, 4vw, 3.7rem); line-height: .95; letter-spacing: .1em; text-transform: uppercase; }
          h2 { font-family: "Saira Stencil One", Impact, sans-serif; font-size: 1.05rem; letter-spacing: .1em; text-transform: uppercase; font-weight: 400; }
          h3 { font-size: .82rem; letter-spacing: .12em; text-transform: uppercase; font-weight: 700; }
          .lede { max-width: 760px; margin-top: 10px; color: var(--text-soft); font-size: .88rem; line-height: 1.65; }
          .topnav { display: flex; flex-wrap: wrap; gap: 14px; justify-content: flex-end; }
          .topnav a { color: var(--text-faint); font-size: .72rem; letter-spacing: .13em; text-decoration: none; text-transform: uppercase; }
          .topnav a:hover, .topnav a:focus-visible { color: var(--amber); }
          .notice { margin: 18px 0; padding: 13px 16px; border: 1px solid rgba(255,180,94,.48); background: rgba(255,180,94,.09); color: #ffd79c; font-size: .84rem; }
          .workspace { display: grid; grid-template-columns: minmax(0, 1fr) 310px; gap: 28px; align-items: start; margin-top: 22px; }
          .workspace-main { min-width: 0; }
          .state-strip { display: grid; grid-template-columns: repeat(4, 1fr); border-top: 1px solid var(--line); border-bottom: 1px solid var(--line); margin-bottom: 24px; }
          .stat { padding: 15px 16px; border-right: 1px solid var(--line); display: grid; gap: 2px; }
          .stat:last-child { border-right: 0; }
          .stat strong { font-size: 1.35rem; color: var(--cyc-white); }
          .stat span { color: var(--text-soft); font-size: .68rem; letter-spacing: .12em; text-transform: uppercase; }
          .stat small { color: var(--text-faint); font-size: .68rem; }
          .stat.warn strong, .stat.warn span { color: var(--amber); }
          .composer-grid { display: grid; grid-template-columns: minmax(340px, .8fr) minmax(480px, 1.2fr); gap: 22px; align-items: start; }
          .panel, .workflow-rail {
            border: 1px solid var(--line);
            background: linear-gradient(180deg, var(--panel-strong), var(--panel));
            padding: 20px;
          }
          .panel-copy { margin: 8px 0 14px; color: var(--text-soft); font-size: .8rem; line-height: 1.6; }
          .model-note { display: inline-block; margin-bottom: 14px; padding: 5px 8px; border: 1px solid rgba(224,138,165,.32); color: var(--rose); font-size: .68rem; }
          .brk-form { display: grid; gap: 14px; }
          .form-grid { display: grid; gap: 12px; }
          .form-grid.two { grid-template-columns: 1fr 1fr; }
          .form-grid.three { grid-template-columns: minmax(180px, 1.2fr) minmax(130px, .7fr) minmax(110px, .55fr); }
          .field { display: grid; gap: 6px; min-width: 0; }
          .field > span { color: var(--text-faint); font-size: .68rem; font-weight: 700; letter-spacing: .12em; text-transform: uppercase; }
          input[type=text], input[type=number], select, textarea {
            width: 100%; min-width: 0; border: 1px solid rgba(115,135,216,.28); border-radius: 0;
            background: rgba(4,4,10,.78); color: var(--cyc-white);
            padding: 10px 11px; font: inherit; font-size: .82rem;
          }
          textarea { min-height: 118px; line-height: 1.55; resize: vertical; }
          input::placeholder, textarea::placeholder { color: rgba(232,244,255,.34); }
          input:focus-visible, select:focus-visible, textarea:focus-visible, button:focus-visible, a:focus-visible { outline: 2px solid var(--cyc-white); outline-offset: 2px; }
          input[type=file] { max-width: 100%; color: var(--text-soft); font-size: .76rem; }
          .file-row { display: flex; align-items: center; justify-content: space-between; gap: 14px; flex-wrap: wrap; }
          .save, .act {
            border: 1px solid rgba(232,244,255,.22); background: transparent; color: var(--cyc-white);
            cursor: pointer; font: inherit; font-size: .72rem; font-weight: 700; letter-spacing: .11em;
            padding: 10px 13px; text-transform: uppercase;
          }
          .save.primary, .voice-act { border-color: var(--amber); background: var(--amber); color: var(--amber-ink); }
          .save:hover, .act:hover { border-color: var(--amber); color: var(--amber); }
          .save.primary:hover, .voice-act:hover { color: var(--amber-ink); filter: brightness(1.08); }
          .workflow-rail { position: sticky; top: 18px; }
          .steps { list-style: none; counter-reset: step; display: grid; gap: 16px; margin-top: 16px; }
          .steps li { counter-increment: step; display: grid; grid-template-columns: 30px 1fr; gap: 10px; }
          .steps li::before { content: counter(step); width: 24px; height: 24px; display: grid; place-items: center; border: 1px solid rgba(255,180,94,.52); color: var(--amber); font-size: .7rem; }
          .steps strong { display: block; margin-bottom: 3px; color: var(--cyc-white); font-size: .78rem; text-transform: uppercase; letter-spacing: .1em; }
          .steps strong, .steps span { grid-column: 2; }
          .steps span, .rail-note p { color: var(--text-soft); font-size: .76rem; line-height: 1.55; }
          .rail-note { margin-top: 20px; padding-top: 16px; border-top: 1px solid var(--line); }
          .rail-note strong { display: block; margin-bottom: 6px; color: var(--rose); font-size: .72rem; text-transform: uppercase; letter-spacing: .1em; }
          .rail-note.amber strong { color: var(--amber); }
          .content-index { margin-top: 30px; }
          .section-head, .group-head { display: flex; justify-content: space-between; align-items: baseline; gap: 18px; }
          .section-head { padding-bottom: 12px; border-bottom: 1px solid var(--line); }
          .index-note, .group-head span { color: var(--text-faint); font-size: .7rem; }
          .break-group { margin-top: 22px; }
          .group-head { margin-bottom: 10px; }
          .list { display: grid; gap: 12px; }
          .brk {
            display: grid; grid-template-columns: minmax(0,1fr) 132px; gap: 18px;
            border: 1px solid rgba(115,135,216,.2); background: rgba(4,4,10,.54); padding: 18px;
          }
          .brk.retired { opacity: .58; }
          .brk-title { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; margin-bottom: 12px; }
          .brk-title strong { color: var(--cyc-white); font-size: .92rem; font-weight: 600; }
          .badge { border: 1px solid rgba(115,135,216,.3); color: var(--text-soft); padding: 3px 7px; font-size: .62rem; letter-spacing: .08em; text-transform: uppercase; }
          .badge.kind { color: var(--rose); border-color: rgba(224,138,165,.34); }
          .badge.status.approved { color: #a9dc9d; border-color: rgba(169,220,157,.38); }
          .badge.status.draft { color: var(--amber); border-color: rgba(255,180,94,.38); }
          .badge.air.ready { color: #a9dc9d; border-color: rgba(169,220,157,.42); }
          .badge.air.warning { color: var(--amber); border-color: var(--amber); }
          .badge.air.muted { color: var(--text-faint); }
          .attachment-grid { display: grid; grid-template-columns: repeat(5, minmax(110px, 1fr)); gap: 10px; margin-bottom: 14px; padding: 10px 0; border-top: 1px solid rgba(115,135,216,.14); border-bottom: 1px solid rgba(115,135,216,.14); }
          .attachment-grid div { min-width: 0; }
          .attachment-grid dt { color: var(--text-faint); font-size: .62rem; letter-spacing: .12em; text-transform: uppercase; }
          .attachment-grid dd { margin: 3px 0 0; color: var(--text-soft); font-size: .74rem; overflow-wrap: anywhere; }
          .script-field textarea { min-height: 138px; font-size: .9rem; }
          .edit-row { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; margin-top: 10px; }
          .prov { color: var(--text-faint); font-size: .68rem; }
          audio.preview { width: 100%; height: 34px; margin-top: 12px; }
          .brk-actions { display: flex; flex-direction: column; gap: 8px; align-items: stretch; }
          .brk-actions .act { width: 100%; }
          .act.danger:hover { border-color: var(--rose); color: var(--rose); }
          .empty { border: 1px dashed rgba(115,135,216,.3); padding: 34px; color: var(--text-soft); }
          .empty strong { display: block; color: var(--cyc-white); margin-bottom: 6px; }
          .empty p { font-size: .8rem; }
          @media (max-width: 1120px) {
            .workspace, .composer-grid { grid-template-columns: 1fr; }
            .workflow-rail { position: static; order: -1; }
            .state-strip { grid-template-columns: repeat(2, 1fr); }
            .stat:nth-child(2) { border-right: 0; }
            .stat:nth-child(-n+2) { border-bottom: 1px solid var(--line); }
          }
          @media (max-width: 720px) {
            .page { width: min(100% - 20px, 1480px); }
            .head, .section-head, .group-head { display: grid; }
            .form-grid.two, .form-grid.three, .attachment-grid, .state-strip { grid-template-columns: 1fr; }
            .stat { border-right: 0; border-bottom: 1px solid var(--line); }
            .stat:last-child { border-bottom: 0; }
            .brk { grid-template-columns: 1fr; }
            .brk-actions { display: grid; grid-template-columns: repeat(2, 1fr); }
          }
        CSS
      end
    end
  end
end
