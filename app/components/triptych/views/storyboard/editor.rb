# frozen_string_literal: true

module Triptych
  module Views
    module Storyboard
      # Compact first-pass Board contact sheet + Scene editor. Server forms are
      # the source of truth; JS enhancement lands in the next iteration.
      class Editor < Triptych::ApplicationComponent
        def initialize(board:, scene:, token:, notice: nil)
          @board, @scene, @token, @notice = board, scene, token, notice
        end

        def view_template
          doctype
          html do
            head do
              title { "Storyboard — #{@board.name}" }
              meta(name: "viewport", content: "width=device-width, initial-scale=1")
              style { raw(Phlex::SGML::SafeValue.new(css)) }
            end
            body do
              header do
                a(href: "/trip/radio") { "← wireless" }
                h1 { "Storyboard / #{@board.name}" }
                nav { Triptych::Storyboard::Board::REALMS.each { |r| a(class: r == @board.realm ? "on" : "", href: "/trip/storyboard/#{r}") { r.tr("_", " ") } } }
              end
              p(class: "notice") { @notice } if @notice
              if @scene then render_scene else render_board end
            end
          end
        end

        private

        def render_board
          section do
            h2 { "seventeen dreams — alphabetical, not ordered" }
            div(class: "grid") do
              @board.scenes.sort_by(&:song_key).each do |scene|
                frame = scene.frames.find { |f| f.status != "retired" }
                plate = frame&.active_plate
                a(class: "card #{frame&.status || 'none'}", href: "/trip/storyboard/#{@board.realm}/#{scene.song_key}") do
                  if plate&.stream_url then img(src: plate.stream_url, alt: scene.name) else div(class: "stub") { scene.intertitle.to_s } end
                  strong { scene.name }
                  small { "#{scene.frames.count} frames · #{frame&.status || 'empty'}" }
                end
              end
            end
          end
        end

        def render_scene
          section(class: "scene") do
            a(href: "/trip/storyboard/#{@board.realm}") { "← board" }
            h2 { @scene.name }
            div(class: "editor") do
              div do
                @scene.frames.each { |f| render_frame(f) }
                form(action: "/trip/storyboard/scenes/#{@scene.id}/draft_structure", method: "post") { input(type: "hidden", name: "authenticity_token", value: @token); button { "Draft from structure" } }
              end
              form(class: "notes", action: "/trip/storyboard/scenes/#{@scene.id}", method: "post") do
                input(type: "hidden", name: "authenticity_token", value: @token); input(type: "hidden", name: "_method", value: "patch")
                %w[intertitle motif elsewhere transition motion_note].each do |f|
                  label { span { f }; textarea(name: f) { @scene.public_send(f).to_s } }
                end
                label { span { "lyric influence" }; select(name: "lyric_influence") { option(value: "") { "board default" }; Triptych::Storyboard::Board::LYRIC_INFLUENCES.each { |v| option(value: v, selected: @scene.lyric_influence == v) { v } } } }
                button { "Save scene text" }
              end
            end
          end
        end

        def render_frame(frame)
          article(class: "frame #{frame.status}") do
            h3 { "#{frame.name} · #{frame.status} · #{frame.in_ms.inspect}–#{frame.out_ms.inspect}ms" }
            div(class: "plates") do
              frame.plates.each do |p|
                div(class: "plate #{'active' if frame.active_plate_id == p.id}") do
                  p.stream_url ? img(src: p.stream_url) : span(class: "stub") { p.frmt }
                  small { "#{p.frmt} / #{p.status}" }
                  form(action: "/trip/storyboard/plates/#{p.id}/activate", method: "post") { input(type: "hidden", name: "authenticity_token", value: @token); button { "activate" } }
                end
              end
            end
            form(action: "/trip/storyboard/frames/#{frame.id}/plates", method: "post", enctype: "multipart/form-data") do
              input(type: "hidden", name: "authenticity_token", value: @token); input(type: "file", name: "image", accept: "image/*", required: true); button { "upload plate" }
            end
            form(action: "/trip/storyboard/frames/#{frame.id}", method: "post") do
              input(type: "hidden", name: "authenticity_token", value: @token); input(type: "hidden", name: "_method", value: "patch")
              input(type: "number", name: "in_ms", value: frame.in_ms); input(type: "number", name: "out_ms", value: frame.out_ms); input(type: "text", name: "caption", value: frame.caption)
              button(name: "commit", value: "save") { "save" }; button(name: "commit", value: "approve") { "approve" }; button(name: "commit", value: "retire") { "retire" }
            end
          end
        end

        def css
          "body{margin:0;background:#140d09;color:#f4e8d1;font-family:'Courier Prime',monospace}a{color:#d9a05b}header{padding:20px;border-bottom:1px solid #6e351a}h1{font-family:'Cinzel Decorative',serif}nav a{margin-right:16px}.on{color:#ff6b2b}.notice{margin:16px 20px;color:#ff6b2b}section{padding:20px}.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:16px}.card{border:1px solid #6e351a;padding:10px;text-decoration:none;display:block}.card img,.plate img{width:100%;aspect-ratio:9/16;object-fit:cover;background:#1f140e}.stub{aspect-ratio:9/16;display:flex;align-items:center;padding:12px;color:#d9a05b;background:#1f140e}.card strong,.card small{display:block;margin-top:8px}.approved{outline:2px solid #d9a05b}.editor{display:grid;grid-template-columns:1fr 360px;gap:20px}.frame{border:1px solid #6e351a;margin-bottom:16px;padding:12px}.plates{display:grid;grid-template-columns:repeat(auto-fill,120px);gap:10px}.plate{border:1px solid #3d1e10;padding:6px}.plate.active{border-color:#ff6b2b}textarea,input,select,button{background:#1f140e;color:#f4e8d1;border:1px solid #6e351a;padding:8px;margin:4px 0}textarea{width:100%;min-height:80px}.notes label{display:block;margin-bottom:10px}button{cursor:pointer;color:#ffb45e}@media(max-width:900px){.editor{grid-template-columns:1fr}}"
        end
      end
    end
  end
end
