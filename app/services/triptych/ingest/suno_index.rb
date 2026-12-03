require "json"

module Triptych
  module Ingest
    # Lookup index over a Suno Explorer library export. Normalizes messy
    # versioned clip titles ("Suckerpunch! - S01", "suckerpunch-B7f",
    # "gondola-cutdrums") down to a base song slug, then matches CATALOG
    # song folder names against it. Lookup-only: never writes entries —
    # this replaces a bulk SunoImporter run so the new catalog isn't
    # polluted with 3k+ metadata-only clips we don't own audio for.
    class SunoIndex
      Match = Struct.new(:clip, :confidence, :candidates, keyword_init: true) do
        def found? = !clip.nil?
      end

      # Trailing version/variant noise on clip titles
      VERSION_RE = %r{
        [\s\-_]+(
          s\d+ | b\d+[a-z]? | v\d+ | mix\d* | cut\w* | demo | wip\d* |
          remaster(ed)? | remastered | \d{4,} | alt\d*
        )$
      }xi

      def initialize(export_path)
        raw = JSON.parse(File.read(export_path))
        clips = raw["clips"] || raw.dig("data", "clips") || raw
        @clips = clips.is_a?(Array) ? clips.select { |c| c.is_a?(Hash) && c["id"] } : []
        @by_id = @clips.to_h { |c| [c["id"], c] }
        @by_slug = Hash.new { |h, k| h[k] = [] }
        @clips.each do |clip|
          next if clip["is_trashed"]
          slug = normalize(clip["title"])
          @by_slug[slug] << clip unless slug.empty?
        end
      end

      def clip_count = @clips.size

      # Match a canonical song title (e.g. CATALOG folder name) to a clip.
      def match(title)
        slug = normalize(title)
        return Match.new(clip: nil, confidence: "none", candidates: 0) if slug.empty?

        hits = @by_slug[slug]
        if hits.one?
          return Match.new(clip: hits.first, confidence: "exact", candidates: 1)
        elsif hits.any?
          return Match.new(clip: best(hits), confidence: "multi", candidates: hits.size)
        end

        # Fallback: unique prefix/substring hit
        fuzzy = @by_slug.select { |s, _| s.start_with?(slug) || slug.start_with?(s) }.values.flatten
        if fuzzy.one?
          Match.new(clip: fuzzy.first, confidence: "fuzzy", candidates: 1)
        elsif fuzzy.any?
          Match.new(clip: best(fuzzy), confidence: "fuzzy-multi", candidates: fuzzy.size)
        else
          Match.new(clip: nil, confidence: "none", candidates: 0)
        end
      end

      # Match a stem entry to a Suno stem clip: the clip whose
      # metadata.stem_from_id == parent clip id and whose
      # stem_type_group_name matches the role group ("Vocals", "Drums", ...).
      def stem_match(parent_clip_id, group_name)
        candidates = @clips.select do |c|
          c.dig("metadata", "stem_from_id") == parent_clip_id &&
            (c.dig("metadata", "stem_type_group_name").to_s.gsub(/\s+/, "_").casecmp(group_name.to_s.gsub(/\s+/, "_")).zero? ||
             c.dig("metadata", "stem_type_name").to_s.gsub(/\s+/, "_").casecmp(group_name.to_s.gsub(/\s+/, "_")).zero?)
        end
        candidates.one? ? candidates.first : best(candidates)
      end

      def by_id(id) = @by_id[id]

      # Normalize any title to a base slug: lowercase, strip parens,
      # collab tails, and trailing version noise; collapse to a-z0-9-.
      def normalize(title)
        t = title.to_s.downcase.strip
        t = t.gsub(/\([^)]*\)/, "")                  # (Mashup), (Percussion), (Remastered)
        t = t.sub(/\s+x\s+\S.*$/, "")               # "x otherartist" collab tails
        prev = nil
        until prev == t                              # peel stacked suffixes: "- S01 - B7f"
          prev = t
          t = t.gsub(VERSION_RE, "").strip
        end
        t.gsub(/['’]/, "")
         .gsub(/[^a-z0-9]+/, "-")
         .gsub(/^-+|-+$/, "")
         .gsub(/-{2,}/, "-")
      end

      private

      def best(clips)
        clips.max_by { |c| [c["upvote_count"].to_i + c["play_count"].to_i, c["created_at"].to_s] }
      end
    end
  end
end
