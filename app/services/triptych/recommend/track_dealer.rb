# frozen_string_literal: true

module Triptych
  module Recommend
    # Full-track sibling of Recommend::Dealer (LFB-401). The seam dealer keeps
    # serving the stem/live-remix session; this one deals the same four roles
    # over AudioProfiler profiles for playlist lanes:
    #
    #   deepen — the same song in another rendition (else its closest neighbour)
    #   shift  — a different song that keeps the current energy and mood
    #   change — shared mood/genre vocabulary, contrasting energy
    #   wild   — the least expected qualifying track
    #
    # Songs already on the lane and songs rated "down" are never dealt. An
    # empty slot stays empty and labelled rather than being faked.
    class TrackDealer
      ROLES = %w[deepen shift change wild].freeze

      Candidate = Struct.new(:role, :profile, :title, :score, :reason, :empty, keyword_init: true) do
        def empty?
          empty
        end
      end

      def initialize(lane:, profiles:, item: nil, overlay: nil)
        @lane = lane
        @profiles = Array(profiles)
        @item = item || lane.items.to_a.last
        @overlay = overlay
      end

      def call
        current = current_profile
        return ROLES.map { |role| empty(role) } unless current

        taken = []
        ROLES.map do |role|
          candidate = send("#{role}_slot", current, pool(current, taken))
          taken << candidate.profile.id unless candidate.empty?
          candidate
        end
      end

      private

      def current_profile
        return nil unless @item

        id = @item.audio_profile_id.to_s
        @profiles.find { |profile| profile.id.to_s == id }
      end

      # Exact renditions already on the lane are never dealt; neither are
      # other renditions of any OTHER song on the lane (one variation per
      # song per playlist). The current song's key stays in the pool so
      # deepen can find its sibling renditions.
      def pool(current, taken)
        current_key = song_key(current)
        lane_ids = @lane.items.map { |item| item.audio_profile_id.to_s }
        lane_keys = @lane.items.filter_map do |item|
          sibling = @profiles.find { |profile| profile.id.to_s == item.audio_profile_id.to_s }
          sibling && song_key(sibling)
        end.uniq - [current_key]
        @profiles.reject do |profile|
          profile.id == current.id ||
            lane_ids.include?(profile.id.to_s) ||
            lane_keys.include?(song_key(profile)) ||
            taken.include?(profile.id) ||
            profile.acoustic_data.blank? ||
            @overlay&.rating_for(profile) == "down"
        end
      end

      def deepen_slot(current, pool)
        key = song_key(current)
        sibling = pool.select { |profile| song_key(profile) == key }
                      .max_by { |profile| [similarity(current, profile), -profile.id.to_i] }
        return candidate("deepen", sibling, similarity(current, sibling), "another rendition of #{title(current)}") if sibling

        nearest = pool.max_by { |profile| [similarity(current, profile), -profile.id.to_i] }
        nearest ? candidate("deepen", nearest, similarity(current, nearest), "no other rendition · closest neighbour") : empty("deepen")
      end

      def shift_slot(current, pool)
        key = song_key(current)
        best = pool.reject { |profile| song_key(profile) == key }
                   .max_by { |profile| [similarity(current, profile), -profile.id.to_i] }
        best ? candidate("shift", best, similarity(current, best), "new song · energy #{energy(best).round(2)} holds the thread") : empty("shift")
      end

      def change_slot(current, pool)
        key = song_key(current)
        options = pool.reject { |profile| song_key(profile) == key }
                      .select { |profile| (energy(profile) - energy(current)).abs >= 0.2 }
        best = options.max_by do |profile|
          [Triptych::Divination::TrackSimilarity.semantic_overlap(current, profile) + (energy(profile) - energy(current)).abs, -profile.id.to_i]
        end
        return empty("change") unless best

        direction = energy(best) > energy(current) ? "lifts" : "drops"
        candidate("change", best, Triptych::Divination::TrackSimilarity.semantic_overlap(current, best), "#{direction} energy to #{energy(best).round(2)} · shared vocabulary")
      end

      def wild_slot(current, pool)
        best = pool.min_by { |profile| [similarity(current, profile), profile.id.to_i] }
        best ? candidate("wild", best, 1.0 - similarity(current, best), "least expected from here") : empty("wild")
      end

      def similarity(a, b)
        return 0.0 unless a && b

        Triptych::Divination::TrackSimilarity.score(a, b)
      end

      def energy(profile)
        profile.acoustic_data.to_h["energy"].to_f
      end

      def song_key(profile)
        Triptych::Radio::SongKey.from_title(title(profile))
      end

      def title(profile)
        profile.title.to_s.presence || File.basename(profile.file_path.to_s, ".*")
      end

      def candidate(role, profile, score, reason)
        Candidate.new(role: role, profile: profile, title: title(profile), score: score.to_f.round(3), reason: reason, empty: false)
      end

      def empty(role)
        Candidate.new(role: role, profile: nil, title: nil, score: nil, reason: "nothing qualifies", empty: true)
      end
    end
  end
end
