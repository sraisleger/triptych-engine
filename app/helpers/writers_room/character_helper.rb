module WritersRoom
  module CharacterHelper
    PSYCHE_METRICS = %w[cynicism hope anxiety confidence trust exhaustion emotional_openness].freeze

    METRIC_COLORS = {
      "cynicism" => "#d9534f",
      "hope" => "#5cb85c",
      "anxiety" => "#f0ad4e",
      "confidence" => "#4a9eff",
      "trust" => "#5cb85c",
      "exhaustion" => "#9b6fe8",
      "emotional_openness" => "#e8a838"
    }.freeze

    METRIC_ICONS = {
      "cynicism" => "eye-off",
      "hope" => "sun",
      "anxiety" => "alert-triangle",
      "confidence" => "shield",
      "trust" => "handshake",
      "exhaustion" => "battery-low",
      "emotional_openness" => "heart"
    }.freeze

    def character_color(character)
      hue = character.name.to_s.chars.sum(&:ord) % 360
      "hsl(#{hue}, 65%, 55%)"
    end

    def character_initials(character)
      character.name.to_s.split(/\s+/).map(&:first).join.upcase[0..1]
    end

    def metric_color(metric)
      METRIC_COLORS[metric.to_s] || "#888"
    end

    def metric_icon(metric)
      METRIC_ICONS[metric.to_s] || "circle"
    end

    def metric_value(profile, metric)
      return 5.0 unless profile&.psychological_state
      profile.psychological_state[metric.to_s].to_f
    end

    def metric_bar_height(value)
      (value.to_f / 10.0 * 100).round
    end

    def vitals_strip(profile)
      return "".html_safe unless profile&.psychological_state

      content_tag :div, class: "wr-vitals-strip", data: { controller: "wr-vitals" } do
        PSYCHE_METRICS.map do |metric|
          value = metric_value(profile, metric)
          content_tag :div, class: "wr-vital", title: "#{metric.humanize}: #{value.round(1)}", style: "--vital-color: #{metric_color(metric)}" do
            content_tag(:div, "", class: "wr-vital__bar", style: "height: #{metric_bar_height(value)}%") +
            content_tag(:span, metric[0..2], class: "wr-vital__label")
          end
        end.join.html_safe
      end
    end

    def archetype_badge(character)
      return "".html_safe unless character.archetype.present?
      content_tag :span, character.archetype.humanize, class: "wr-archetype-badge wr-archetype--#{character.archetype}"
    end

    def model_chip(character)
      model = character.configured_model rescue "haiku"
      short = model.to_s.split("/").last || model.to_s
      content_tag :span, short, class: "wr-model-chip", title: "LLM: #{model}"
    end

    def narrative_event_icon(event_name)
      {
        betrayal: "heart-crack",
        epiphany: "lightbulb",
        breakdown: "cloud-lightning",
        reconciliation: "handshake",
        defiance: "flame"
      }[event_name.to_sym] || "sparkles"
    end

    def narrative_event_color(event_name)
      {
        betrayal: "var(--wr-event-betrayal)",
        epiphany: "var(--wr-event-epiphany)",
        breakdown: "var(--wr-event-breakdown)",
        reconciliation: "var(--wr-event-reconciliation)",
        defiance: "var(--wr-event-defiance)"
      }[event_name.to_sym] || "var(--wr-accent-subtext)"
    end

    def format_effects(effects)
      return "".html_safe unless effects.present?
      effects.map do |metric, delta|
        sign = delta.to_f >= 0 ? "+" : ""
        cls = delta.to_f >= 0 ? "wr-effect--up" : "wr-effect--down"
        content_tag :span, "#{metric} #{sign}#{delta}", class: "wr-effect #{cls}"
      end.join(" ").html_safe
    end
  end
end
