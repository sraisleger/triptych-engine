require "yaml"

module Triptych
  module SongReadings
    class Parser
      HEADER = /\A\*\*(\d+)\.\s+(.+?)\s*\*\*\s*\|\s*Hexagram\s+(\d+),\s*(.+?)\s*\z/
      REVERSED = /\s*\(rev\.\)\z/
      SUIT_DIRS = {
        "major" => "MAJOR", "cups" => "CUPS", "swords" => "SWORDS",
        "wands" => "WANDS", "pentacles" => "PENTACLES"
      }.freeze

      attr_reader :cards_index

      def self.default_cards_index
        path = File.expand_path("../../../../data/tarot_prompts.yml", __dir__)
        yml = YAML.safe_load_file(path)
        SUIT_DIRS.each_with_object({}) { |(suit, dir), index| index[dir] = yml.fetch("cards").fetch(suit).keys }
      end

      def initialize(cards_index: self.class.default_cards_index)
        @cards_index = cards_index
      end

      def parse(markdown)
        readings = []
        current = nil
        state = nil

        markdown.each_line do |raw|
          line = raw.strip
          if (m = line.match(HEADER))
            readings << current if current
            current = { position: m[1].to_i, title: m[2].strip,
                        hexagram_number: m[3].to_i, hexagram_name: m[4].strip,
                        cards: nil, prose: +"" }
            state = :awaiting_cards
          elsif current && state == :awaiting_cards && line.start_with?("*")
            current[:cards] = parse_cards(line.delete_prefix("*").delete_suffix("*"))
            state = :collecting_prose
          elsif current && state == :collecting_prose
            if line.empty?
              state = :closed unless current[:prose].empty?
            else
              current[:prose] << " " unless current[:prose].empty?
              current[:prose] << line
            end
          end
        end
        readings << current if current
        readings
      end

      private

      def parse_cards(line)
        line.split("·").map(&:strip).reject(&:empty?).map do |token|
          reversed = token.sub!(REVERSED, "") ? true : false
          name = token.strip
          slug = slugify(name)
          { "name" => name, "slug" => slug, "dir" => dir_for(slug), "reversed" => reversed }
        end
      end

      def slugify(name)
        name.downcase.gsub(/[^a-z0-9]+/, "_").gsub(/\A_+|_+\z/, "")
      end

      def dir_for(slug)
        cards_index.each { |dir, slugs| return dir if slugs.include?(slug) }
        raise KeyError, "unknown tarot card: #{slug.inspect} — not in tarot_prompts.yml"
      end
    end
  end
end
