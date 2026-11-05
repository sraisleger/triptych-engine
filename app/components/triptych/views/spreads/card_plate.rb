module Triptych
  module Views
    module Spreads
      class CardPlate < Triptych::ApplicationComponent
        ROMAN = %w[0 I II III IV V VI VII VIII IX X XI XII XIII XIV XV XVI XVII XVIII XIX XX XXI].freeze

        PHASE_COLORS = {
          "opening"         => "text-cobalt-light",
          "rising_action"   => "text-cobalt-light",
          "midpoint"        => "text-rose-light",
          "climax"          => "text-cyc-white",
          "resolution"      => "cyc-resolution"
        }.freeze

        def initialize(card:)
          @card = card
        end

        def view_template
          section(class: "triptych-card-plate") do
            div(class: "cyc-card-head") do
              div(class: "cyc-card-title-group") do
                if @card.major?
                  span(class: "cyc-roman") { roman_numeral }
                end
                h3(class: "cyc-card-name") { @card.card_name }
              end
              div(class: "cyc-card-meta") do
                if @card.reversed?
                  span(class: "cyc-reversed") { "Reversed" }
                end
                span(class: phase_color) { @card.phase.humanize }
              end
            end

            div(class: "cyc-card-body") do
              if @card.reversed?
                render_reversed_meaning
              else
                render_upright_meaning
              end
            end

            render_axis_summary
          end
        end

        private

        def roman_numeral
          return @card.roman_numeral if @card.respond_to?(:roman_numeral) && @card.roman_numeral
          ROMAN[@card.position] || @card.position.to_s
        end

        def phase_color
          PHASE_COLORS[@card.phase] || "cyc-resolution"
        end

        def render_upright_meaning
          meanings = @card.axis&.dig("upright_meanings") || @card.axis&.dig(:upright_meanings) || []
          p(class: "cyc-card-meaning") do
            meanings.first(3).join(" · ")
          end
        end

        def render_reversed_meaning
          meanings = @card.axis&.dig("reversed_meanings") || @card.axis&.dig(:reversed_meanings) || []
          p(class: "cyc-card-meaning cyc-card-meaning--reversed") do
            meanings.first(3).join(" · ")
          end
        end

        def render_axis_summary
          axis = @card.axis || {}
          return unless axis.present?
          div(class: "cyc-axis-tags") do
            render_axis_tag("Domain", axis["domain"] || axis[:domain])
            render_axis_tag("Selects", axis["selects"] || axis[:selects])
            if axis["require_vocal"] || axis[:require_vocal]
              render_axis_tag("Vocal", "required")
            end
            if axis["prefer_instrumental"] || axis[:prefer_instrumental]
              render_axis_tag("Vocal", "instrumental")
            end
            if (arr = axis["arrangement_bias"] || axis[:arrangement_bias])
              render_axis_tag("Arrangement", arr)
            end
            if (density = axis["density"] || axis[:density])
              render_axis_tag("Density", density)
            end
          end
        end

        def render_axis_tag(label, value)
          return unless value
          span(class: "cyc-axis-tag") do
            plain label
            plain ": "
            span() { value.to_s }
          end
        end
      end
    end
  end
end
