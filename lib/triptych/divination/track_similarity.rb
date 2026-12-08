# frozen_string_literal: true

module Triptych
  module Divination
    # Cheap, deterministic similarity between two AudioProfiler profiles:
    # acoustic closeness (energy, tempo) plus semantic overlap (moods, genres).
    # Shared by the ratings overlay (similarity fills) and the full-track
    # dealer. Returns 0.0..1.0.
    module TrackSimilarity
      module_function

      def features(profile)
        acoustic = profile.acoustic_data.to_h
        semantic = profile.semantic_data.to_h
        {
          energy: acoustic["energy"].to_f,
          bpm: acoustic["bpm"].to_f,
          moods: Array(semantic["moods"]).map { |m| m.to_s.downcase },
          genres: (Array(semantic["primary_genres"]) + Array(semantic["subgenres"])).map { |g| g.to_s.downcase }
        }
      end

      def score(a, b)
        fa = a.is_a?(Hash) ? a : features(a)
        fb = b.is_a?(Hash) ? b : features(b)
        energy = 1.0 - (fa[:energy] - fb[:energy]).abs.clamp(0.0, 1.0)
        tempo = fa[:bpm].positive? && fb[:bpm].positive? ? 1.0 - ((fa[:bpm] - fb[:bpm]).abs / 60.0).clamp(0.0, 1.0) : 0.5
        moods = jaccard(fa[:moods], fb[:moods])
        genres = jaccard(fa[:genres], fb[:genres])
        ((energy * 0.35) + (tempo * 0.2) + (moods * 0.3) + (genres * 0.15)).round(4)
      end

      def semantic_overlap(a, b)
        fa = a.is_a?(Hash) ? a : features(a)
        fb = b.is_a?(Hash) ? b : features(b)
        ((jaccard(fa[:moods], fb[:moods]) * 0.65) + (jaccard(fa[:genres], fb[:genres]) * 0.35)).round(4)
      end

      def jaccard(a, b)
        return 0.0 if a.empty? || b.empty?

        (a & b).size.to_f / (a | b).size
      end
    end
  end
end
