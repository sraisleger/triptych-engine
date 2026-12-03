# frozen_string_literal: true

module Triptych
  # TagColors — contrived similarity-preserving tag→color system.
  #
  # No standard solution exists for "similar tag groups should LOOK similar",
  # so: every tag in the catalog vocabulary owns a fixed hue, assigned by its
  # alphabetical position spread evenly around the color wheel. A card's
  # color is the circular mean of its tags' hues —
  #
  #   exact same tag set   → exactly the same hue (deterministic)
  #   overlapping tag sets → nearby hues (shared tags dominate the mean)
  #
  # Hue averaging is circular (mean of unit vectors) so 350° + 10° averages
  # to 0°, not 180°. Saturation/lightness are fixed for dark-theme legibility;
  # only hue carries information. Weighted: genres count double (they're the
  # stronger style signal), moods single.
  #
  # Tune points after seeing it live: GENRE_WEIGHT, the hue wheel ordering
  # (alphabetical is arbitrary — a semantic ordering would cluster better),
  # and the saturation/lightness constants.
  module TagColors
    GENRE_WEIGHT = 2
    SATURATION = 42   # percent — muted enough for dark surfaces
    LIGHTNESS_BG = 16 # percent — card background tint
    LIGHTNESS_EDGE = 38 # percent — border, readable but not loud

    module_function

    # hue in degrees 0..360 for one tag within its vocabulary
    def hue_for(tag, vocabulary)
      idx = vocabulary.index(tag.to_s.downcase)
      return nil unless idx
      return 0.0 if vocabulary.size < 2
      (idx.to_f / vocabulary.size) * 360.0
    end

    # genres/moods: arrays of strings; vocabulary: sorted unique tag universe.
    # Returns hue degrees or nil when no tags resolve.
    def hue_for_card(genres:, moods:, vocabulary:)
      weighted = []
      Array(genres).each do |g|
        h = hue_for(g, vocabulary)
        GENRE_WEIGHT.times { weighted << h } if h
      end
      Array(moods).each do |m|
        h = hue_for(m, vocabulary)
        weighted << h if h
      end
      return nil if weighted.empty?
      circular_mean(weighted)
    end

    def circular_mean(degrees)
      radians = degrees.map { |d| d * Math::PI / 180.0 }
      sin_sum = radians.sum { |r| Math.sin(r) }
      cos_sum = radians.sum { |r| Math.cos(r) }
      return degrees.first if sin_sum.abs < 1e-9 && cos_sum.abs < 1e-9
      angle = Math.atan2(sin_sum, cos_sum) * 180.0 / Math::PI
      (angle + 360.0) % 360.0
    end

    # Inline style string for a card, or "" when tagless (neutral default).
    def card_style(genres:, moods:, vocabulary:)
      hue = hue_for_card(genres: genres, moods: moods, vocabulary: vocabulary)
      return "" unless hue
      h = hue.round(1)
      "background: hsla(#{h}, #{SATURATION}%, #{LIGHTNESS_BG}%, 0.55); " \
      "border-color: hsl(#{h}, #{SATURATION}%, #{LIGHTNESS_EDGE}%);"
    end

    # The shared vocabulary: sorted union of all genre+mood tags present in
    # the pool. Stable ordering matters — hues shift when the vocabulary
    # changes, which is fine (colors re-derive on every render).
    def vocabulary_for(profiles)
      profiles.flat_map do |p|
        sem = p.semantic_data.to_h
        Array(sem["primary_genres"]) + Array(sem["moods"])
      end.map { |t| t.to_s.downcase }.uniq.sort
    end
  end
end
