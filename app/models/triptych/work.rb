module Triptych
  class Work < ApplicationRecord
    has_many :takes, dependent: :destroy
    has_many :stems, through: :takes

    validates :slug, presence: true, uniqueness: true
    validates :title, presence: true

    def self.find_or_create_from_med(entry)
      archetype = derive_archetype(entry)
      work = find_or_create_by!(archetype_key: archetype) do |w|
        w.slug = archetype.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/^-|-$/, "")
        w.title = entry["title"]
      end
      work
    end

    def self.derive_archetype(entry)
      lineage = parse_lineage(entry["lineage"])
      lineage["cover_of"] || lineage["mashup_of"] || entry["title"]&.downcase&.gsub(/[^a-z0-9]+/, "-")
    end

    def self.parse_lineage(raw)
      return {} if raw.nil? || raw.empty?
      JSON.parse(raw)
    rescue JSON::ParserError
      {}
    end
  end
end
