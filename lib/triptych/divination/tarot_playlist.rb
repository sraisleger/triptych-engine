# frozen_string_literal: true

module Triptych
  module Divination
    # Turns a persisted tarot Spread into a phase-sequenced trackset: each
    # card governs its stretch of the playlist through the phase query stored
    # on its SpreadCard, so the lane plays the reading left to right rather
    # than one blended pool. Optional pieces:
    #
    #   overlay  — RatingsOverlay (favs lock / downs drop / similarity fills)
    #   song_key — an album song card's song, locked at the head of the reading
    class TarotPlaylist
      DEFAULT_LIMIT = 14

      def initialize(spread:, profiles:, overlay: nil, song_key: nil, limit: DEFAULT_LIMIT)
        @spread = spread
        @profiles = Array(profiles)
        @overlay = overlay
        @song_key = song_key.presence
        @limit = limit.to_i.clamp(6, 16)
        @resolver = AudioProfileResolver.new(profiles: @profiles, limit: 64)
      end

      def call
        cards = @spread.phase_cards
        return { tracks: [], summary: empty_summary, phases: [], locked_song: nil } if cards.empty? || @profiles.empty?

        used = []
        tracks = []
        summaries = []
        locked = locked_song_profile

        if locked
          used << Triptych::Radio::SongKey.for_profile(locked)
          tracks << song_lock_track(locked, cards.first)
        end

        allocation(cards.size, @limit - tracks.size).each_with_index do |count, idx|
          card = cards[idx]
          next if count <= 0

          ranked = @resolver.resolve(card.phase_query.to_h.deep_symbolize_keys).reject do |row|
            used.include?(Triptych::Radio::SongKey.for_profile(row[:profile]))
          end
          rows = if @overlay
            result = @overlay.apply(ranked, limit: count, fav_profiles: @overlay.fav_profiles_in(@profiles))
            summaries << result[:summary]
            result[:rows]
          else
            ranked.first(count)
          end

          rows.each do |row|
            used << Triptych::Radio::SongKey.for_profile(row[:profile])
            tracks << row.merge(tarot_phase: card.phase, tarot_card: card.card_name, tarot_reversed: card.reversed?)
          end
        end

        {
          tracks: tracks,
          summary: @overlay ? RatingsOverlay.merge_summaries(summaries) : empty_summary,
          phases: cards.map { |card| { "phase" => card.phase, "card" => card.card_name, "count" => tracks.count { |t| t[:tarot_card] == card.card_name && t[:tarot_phase] == card.phase } } },
          locked_song: locked && { "song_key" => @song_key, "title" => locked.title }
        }
      end

      private

      def allocation(slots, total)
        return Array.new(slots, 0) if total <= 0

        base, extra = total.divmod(slots)
        Array.new(slots) { |idx| base + (idx < extra ? 1 : 0) }
      end

      def locked_song_profile
        return nil unless @song_key

        @profiles.select { |profile| Triptych::Radio::SongKey.from_title(profile.title.to_s) == @song_key }
                 .min_by { |profile| [profile.title.to_s.length, profile.id] }
      end

      def song_lock_track(profile, card)
        acoustic = profile.acoustic_data.to_h
        {
          id: profile.id,
          type: "audio_profile",
          title: profile.title,
          profile: profile,
          file_path: profile.file_path,
          bpm: acoustic["bpm"],
          energy: acoustic["energy"],
          key: acoustic["key"],
          duration: acoustic["duration_sec"],
          score: 1.0,
          matched_terms: [],
          reason: "song card drawn · locked",
          overlay: "song card lock",
          tarot_phase: card.phase,
          tarot_card: card.card_name,
          tarot_reversed: card.reversed?
        }
      end

      def empty_summary
        { "active" => false, "locked" => 0, "dropped" => 0, "filled" => 0, "locked_titles" => [], "dropped_titles" => [] }
      end
    end
  end
end
