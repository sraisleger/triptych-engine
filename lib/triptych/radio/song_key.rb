# frozen_string_literal: true

module Triptych
  module Radio
    # SongKey — the identity of a SONG across lanes, renditions and items
    # (spec v0.3 §Break model, OD-1). Breaks anchor to songs, not to the
    # per-lane items that drag-drop reshuffles.
    #
    # Derivation: item title with the variant suffix stripped
    # (`Suckerpunch-2` → `suckerpunch`), apostrophes folded BEFORE
    # parameterizing so contractions join (`Mood I'm In` → `mood-im-in`,
    # matching `data/lyrics/mood-im-in.md`).
    module SongKey
      VARIANT_SUFFIX = /[-–—_\s]\d+\z/.freeze

      module_function

      def for(item)
        from_title(item.snapshot["title"].presence || fallback_title(item))
      end

      def from_title(title)
        base = title.to_s.strip.sub(VARIANT_SUFFIX, "")
        base = base.gsub(/['’‘`"]/, "")
        base.parameterize
      end

      # The song identity of an AudioProfiler profile — title when present,
      # file basename otherwise. Variations of one song share a key, which is
      # what generated-playlist dedupe keys on.
      def for_profile(profile)
        title = profile.title.to_s.presence || File.basename(profile.file_path.to_s, ".*")
        from_title(title)
      end

      def fallback_title(item)
        File.basename(item.file_path.to_s, ".*")
      end

      # The lyrics document this key resolves to, when one exists.
      def lyrics_path(key, root: nil)
        root ||= Triptych::Engine.root.join("data/lyrics") if defined?(Triptych::Engine)
        root ||= Pathname.new(File.expand_path("../../../data/lyrics", __dir__))
        path = root.join("#{key}.md")
        path.exist? ? path : nil
      end
    end
  end
end
