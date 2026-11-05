module WritersRoom
  module NavigationHelper
    def wr_breadcrumbs(*crumbs)
      return "".html_safe if crumbs.empty?

      content_tag :nav, class: "wr-breadcrumbs", aria: { label: "Breadcrumb" } do
        content_tag :ol, class: "wr-breadcrumbs__list" do
          crumbs.map.with_index do |(text, path), index|
            is_current = index == crumbs.length - 1

            content_tag :li, class: "wr-breadcrumbs__item" do
              if is_current || path.nil?
                content_tag :span, text, class: "wr-breadcrumbs__current", aria: { current: "page" }
              else
                link_to text, path, class: "wr-breadcrumbs__link"
              end
            end
          end.join.html_safe
        end
      end
    end

    def wr_project_tabs(project, current:)
      items = [
        { name: "Overview", path: project_path(project), key: :overview },
        { name: "Cast", path: cast_project_path(project), key: :cast },
        { name: "Scenes", path: board_project_path(project), key: :board },
        { name: "Structure", path: structure_project_path(project), key: :structure },
        { name: "Publications", path: publications_project_path(project), key: :publications },
        { name: "Activity", path: activity_project_path(project), key: :activity }
      ]

      content_tag :nav, class: "wr-tabs", role: "navigation", data: { controller: "wr-tabs" } do
        content_tag :ul, class: "wr-tabs__list" do
          items.map do |item|
            is_current = item[:key] == current

            content_tag :li, class: "wr-tabs__item" do
              if is_current
                content_tag :span, item[:name],
                  class: "wr-tabs__link wr-tabs__link--active",
                  aria: { current: "page" }
              else
                link_to item[:name], item[:path], class: "wr-tabs__link"
              end
            end
          end.join.html_safe
        end
      end
    end

    def wr_character_tabs(project, character, current:)
      items = [
        { name: "Dossier", path: project_character_path(project, character), key: :dossier },
        { name: "Direction", path: project_character_direction_path(project, character), key: :direction },
        { name: "Psyche", path: project_character_psyche_path(project, character), key: :psyche }
      ]

      content_tag :nav, class: "wr-tabs", role: "navigation" do
        content_tag :ul, class: "wr-tabs__list" do
          items.map do |item|
            is_current = item[:key] == current

            content_tag :li, class: "wr-tabs__item" do
              if is_current
                content_tag :span, item[:name],
                  class: "wr-tabs__link wr-tabs__link--active",
                  aria: { current: "page" }
              else
                link_to item[:name], item[:path], class: "wr-tabs__link"
              end
            end
          end.join.html_safe
        end
      end
    end

    def clean_tags(text)
      text.to_s
          .gsub(/\[QUESTION_ID:\s*\d+\]/i, '')
          .gsub(/\[READY_TO_GENERATE\]/i, '')
          .strip
    end

    def drama_enabled?
      defined?(WritersRoom::Engines::Dramatica) &&
        WritersRoom::Engine.root.join("lib/writers_room/engines/dramatica").exist? &&
        WritersRoom::Engine.routes.url_helpers.respond_to?(:drama_root_path)
    rescue StandardError
      false
    end

    def wr_icon(name, **options, &block)
      size = options.delete(:size) || 18
      css_class = ["wr-icon", options[:class]].compact.join(" ")
      options[:class] = css_class
      options[:width] = size
      options[:height] = size
      options[:aria] = { hidden: true } unless options.key?(:aria)

      if defined?(rails_icons)
        rails_icons(name, **options, &block)
      else
        content_tag :span, "", class: css_class, **options
      end
    end

    def status_chip(status, label: nil)
      label ||= status.to_s.humanize
      content_tag :span, label, class: "wr-status-chip wr-status-chip--#{status}"
    end

    def phase_label(phase)
      phase.to_s.humanize.downcase
    end

    def format_cost(cost)
      return "—" if cost.nil? || cost.zero?
      "$%.2f" % cost.to_f
    end
  end
end
