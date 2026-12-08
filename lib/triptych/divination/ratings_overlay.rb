# frozen_string_literal: true

module Triptych
  module Divination
    # Listener ratings applied to a generated selection (LFB-403):
    #
    #   downs drop     — songs whose latest explicit rating is "down" never enter
    #   favs lock      — "fav" songs that already qualify for the reading are
    #                    guaranteed a place (capped at half the selection)
    #   similarity fills — slots vacated by drops go to the qualifying tracks
    #                    most similar to the listener's favorites
    #
    # Works on any ranked candidate list whose rows carry `:profile` and
    # `:score` (AudioProfileResolver tracks, CosmologicalTrackset rows), so
    # every divination player shares one policy. Ratings pool across lanes by
    # audio_profile_id (OD-5) via Feedback::Favorites.latest_by_song.
    class RatingsOverlay
      attr_reader :ratings

      def self.from_feedback(listener: nil)
        new(ratings: Triptych::Feedback::Favorites.latest_by_song(listener: listener))
      rescue StandardError
        new(ratings: {})
      end

      def initialize(ratings:)
        @ratings = ratings || {}
      end

      def rating_for(profile)
        ratings.dig(Triptych::Feedback::Favorites.membership_key(profile.id, profile.file_path), :rating) ||
          ratings.dig(Triptych::Feedback::Favorites.membership_key(nil, profile.file_path), :rating)
      end

      def fav_profile_ids
        ratings.values.select { |row| row[:rating] == "fav" }.filter_map { |row| row[:audio_profile_id].presence&.to_s }
      end

      def fav_profiles_in(pool)
        ids = fav_profile_ids
        Array(pool).select { |profile| ids.include?(profile.id.to_s) }
      end

      def active?
        ratings.values.any? { |row| %w[fav down].include?(row[:rating]) }
      end

      # ranked: candidate rows sorted best-first (may exceed limit).
      # fav_profiles: profiles to measure similarity against (defaults to favs
      # found in ranked). Returns { rows:, summary: }.
      def apply(ranked, limit:, fav_profiles: nil)
        ranked = Array(ranked)
        limit = limit.to_i
        baseline = ranked.first(limit)
        kept = ranked.reject { |row| rating_for(row[:profile]) == "down" }
        dropped = baseline.select { |row| rating_for(row[:profile]) == "down" }

        favs = kept.select { |row| rating_for(row[:profile]) == "fav" }
        locked = favs.first([limit / 2, 1].max)
        chosen = locked.map { |row| annotate(row, "fav lock") }
        base_pool = kept.first(limit).reject { |row| locked.include?(row) }
        open_slots = limit - chosen.size
        regular = base_pool.first([open_slots - dropped.size, 0].max)
        chosen.concat(regular)

        fill_needed = limit - chosen.size
        filled = []
        if fill_needed.positive?
          references = (fav_profiles || favs.map { |row| row[:profile] }).compact
          remaining = kept.reject { |row| chosen.any? { |c| c[:profile].id == row[:profile].id } }
          remaining = rank_by_similarity(remaining, references) if references.any?
          filled = remaining.first(fill_needed).map { |row| annotate(row, references.any? ? "similarity fill" : "next qualifying") }
          chosen.concat(filled)
        end

        rows = chosen.sort_by { |row| [row[:overlay] == "fav lock" ? 0 : 1, -row[:score].to_f] }
        {
          rows: rows,
          summary: {
            "active" => active?,
            "locked" => locked.size,
            "dropped" => dropped.size,
            "filled" => filled.size,
            "locked_titles" => locked.map { |row| row[:title] }.compact,
            "dropped_titles" => dropped.map { |row| row[:title] }.compact
          }
        }
      end

      # Drop-in for AudioProfileResolver inside Divination::Dealer: resolves
      # the full ranked pool, then applies the overlay at the resolver's limit.
      class Resolver
        attr_reader :overlay, :limit, :profiles, :summaries

        def initialize(overlay:, profiles:, limit: AudioProfileResolver::DEFAULT_LIMIT)
          @overlay = overlay
          @profiles = profiles
          @limit = limit.to_i.clamp(1, 64)
          @full = AudioProfileResolver.new(profiles: profiles, limit: 64)
          @summaries = []
        end

        def resolve(pool_query, limit: @limit, exclude_ids: [])
          ranked = @full.resolve(pool_query).reject { |row| exclude_ids.include?(row[:id]) }
          result = overlay.apply(ranked, limit: limit, fav_profiles: overlay.fav_profiles_in(profiles))
          @summaries << result[:summary]
          result[:rows]
        end

        def resolve_for_phase(pool_query, phase, limit: @limit, exclude_ids: [])
          resolve(AxisMapper.new.phase_query(pool_query.to_h.deep_symbolize_keys, phase.to_sym), limit: limit, exclude_ids: exclude_ids)
        end

        def summary
          RatingsOverlay.merge_summaries(@summaries)
        end
      end

      def self.merge_summaries(list)
        list = Array(list)
        {
          "active" => list.any? { |s| s["active"] },
          "locked" => list.sum { |s| s["locked"].to_i },
          "dropped" => list.sum { |s| s["dropped"].to_i },
          "filled" => list.sum { |s| s["filled"].to_i },
          "locked_titles" => list.flat_map { |s| Array(s["locked_titles"]) }.uniq,
          "dropped_titles" => list.flat_map { |s| Array(s["dropped_titles"]) }.uniq
        }
      end

      private

      def rank_by_similarity(rows, references)
        refs = references.map { |profile| TrackSimilarity.features(profile) }
        rows.sort_by do |row|
          features = TrackSimilarity.features(row[:profile])
          -refs.map { |ref| TrackSimilarity.score(features, ref) }.max.to_f
        end
      end

      def annotate(row, tag)
        reason = [row[:reason].presence, tag].compact.join(" · ")
        row.merge(overlay: tag, reason: reason)
      end
    end
  end
end
