# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Feedback
    # The auto-generated favorites lane (spec v0.3 §v3): membership = songs
    # whose LATEST explicit rating is "fav", pooled across all lanes via
    # audio_profile_id (OD-5). Reorderable/playable like a normal lane —
    # sync only appends new favs at the end and soft-deletes dropped ones,
    # never touches order.
    #
    # Membership key: audio_profile_id when present, else file_path — so
    # rows stay resolvable even if the originating lane item is deleted.
    module Favorites
      LANE_NAME = "Favorites"
      LANE_MARKER = "favorites"

      module_function

      def lane
        Triptych::Playlists::Lane.active.find_by("json_extract(data, '$.auto') = ?", LANE_MARKER)
      end

      def find_or_create_lane!
        lane || Triptych::Playlists::Lane.create!(
          name: LANE_NAME,
          data: { "auto" => LANE_MARKER }
        )
      end

      # Latest explicit rating per membership key, across all lanes.
      # Returns { key => { rating:, file_path:, song_title:, audio_profile_id: } }.
      # `listener:` is the multi-listener seam (LFB-202); nil today.
      def latest_by_song(listener: nil)
        rows = Triptych::Feedback::Rating.explicit
        rows = rows.where("json_extract(data, '$.listener_id') = ?", listener.to_s) if listener
        rows.order(:created_at).each_with_object({}) do |row, map|
          key = membership_key(row.read_data("audio_profile_id"), row.read_data("file_path"))
          next unless key

          map[key] = {
            rating: row.rating,
            file_path: row.read_data("file_path"),
            song_title: row.read_data("song_title"),
            audio_profile_id: row.read_data("audio_profile_id"),
            rated_at: row.created_at
          }
        end
      end

      def membership_key(profile_id, file_path)
        return "profile:#{profile_id}" if profile_id.present?
        return "file:#{file_path}" if file_path.present?

        nil
      end

      # Song-level dedupe (operator rule 2026-12-06): variations of one song
      # are separate membership keys, but the lane may only ever carry one
      # rendition of a song. The most recently fav'd rendition wins; the rest
      # drop out of membership and are soft-deleted below.
      def dedupe_favs_by_song(favs)
        winners = {}
        favs.each do |key, fav|
          song = Triptych::Radio::SongKey.from_title(
            fav[:song_title].presence || File.basename(fav[:file_path].to_s, ".*")
          )
          winner = [winners[song], [key, fav]].compact.max_by { |(_, f)| f[:rated_at] || Time.at(0) }
          winners[song] = winner
        end
        winners.values.to_h
      end

      # Recompute membership. Returns the lane.
      def sync!
        lane = find_or_create_lane!
        favs = dedupe_favs_by_song(latest_by_song.select { |_, v| v[:rating] == "fav" })

        existing = lane.items.index_by do |item|
          membership_key(item.audio_profile_id, item.file_path)
        end

        # drop items whose song is no longer fav'd
        existing.each do |key, item|
          item.soft_delete! unless favs.key?(key)
        end

        # append new favs at the end, preserving manual order otherwise
        favs.each do |key, fav|
          next if existing.key?(key)

          lane.add_item!(
            file_path: fav[:file_path],
            audio_profile_id: fav[:audio_profile_id],
            snapshot: { "title" => fav[:song_title] }
          )
        end

        lane.resequence!
        lane
      end
    end
  end
end
