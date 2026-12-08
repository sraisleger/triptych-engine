# frozen_string_literal: true

require "yaml"

module Triptych
  module Radio
    module SongLore
      FIELDS = %w[
        host_name
        guests_and_status
        physical_anchor
        unspoken_truth
        thematic_bridge
      ].freeze

      module_function

      def for(song_key, root: nil)
        path = Triptych::Radio::SongKey.lyrics_path(song_key, root: root)
        return {} unless path

        frontmatter = parse_frontmatter(path)
        quiet = frontmatter["quiet_between_us"] || frontmatter["quiet-between-us"] || {}
        quiet = quiet.to_h.stringify_keys if quiet.respond_to?(:to_h)
        quiet ||= {}

        FIELDS.each_with_object({}) do |field, out|
          dashed = field.tr("_", "-")
          value = quiet[field].presence || quiet[dashed].presence ||
                  frontmatter["quiet_#{field}"].presence || frontmatter["quiet-#{dashed}"].presence
          out[field] = value.to_s.strip if value.present?
        end
      rescue StandardError
        {}
      end

      def parse_frontmatter(path)
        text = File.read(path)
        match = text.match(/\A---\s*\n(.*?)\n---\s*\n/m)
        return {} unless match

        data = YAML.safe_load(match[1], permitted_classes: [Date, Time, DateTime], aliases: false) || {}
        data.to_h.stringify_keys
      end

      def present?(lore)
        FIELDS.any? { |field| lore[field].present? }
      end

      def prompt_lines(lore)
        labels = {
          "host_name" => "Host",
          "guests_and_status" => "Guests and relationship status",
          "physical_anchor" => "Physical anchor",
          "unspoken_truth" => "Turning point / unspoken truth",
          "thematic_bridge" => "Lyric / thematic bridge"
        }
        FIELDS.filter_map do |field|
          value = lore[field]
          "#{labels[field]}: #{value}" if value.present?
        end
      end
    end
  end
end
