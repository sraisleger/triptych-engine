module Triptych
  module Suno
    # Dashboard payload builder. Joins the export's liked-song universe
    # against catalog.db to answer: unlocked? downloaded? stemmed? genre
    # coverage? lyric stage? — plus playlist + change-tracking summaries.
    #
    #   Triptych::Suno::Report.call(scope: "missing_stems")
    class Report
      SCOPES = %w[all need_unlock unlocked downloaded stemmed
                  missing_download missing_stems instrumentals].freeze

      def self.call(library: nil, scope: "all")
        scope = scope.to_s
        new(library).call(scope: scope.empty? ? "all" : scope)
      end

      def initialize(library = nil)
        @lib = library || Triptych::Suno::Library.new
        @catalog = @lib.catalog_state
      end

      def call(scope: "all")
        rows = @lib.song_rows(liked_only: true, catalog: @catalog)
        {
          meta: @lib.export_meta,
          stats: stats(rows),
          rows: scoped(rows, scope),
          total: rows.size,
          scope: SCOPES.include?(scope) ? scope : "all",
          genres: genre_rollup(rows),
          playlists: playlist_rows,
          diff: @lib.diff_against_snapshot,
          snapshots: @lib.snapshots.size
        }
      end

      private

      def scoped(rows, scope)
        case scope
        when "need_unlock"      then rows.select { |r| r[:unlocked_count].zero? }
        when "unlocked"         then rows.select { |r| r[:unlocked_count].positive? }
        when "downloaded"       then rows.select { |r| r[:downloaded] }
        when "stemmed"          then rows.select { |r| r[:stemmed] }
        when "missing_download" then rows.select { |r| r[:unlocked_count].positive? && !r[:downloaded] }
        when "missing_stems"    then rows.select { |r| r[:downloaded] && !r[:stemmed] }
        when "instrumentals"    then rows.select { |r| r[:instrumental] }
        else rows
        end
      end

      def stats(rows)
        {
          liked_songs: rows.size,
          liked_clips: @lib.liked.size,
          unlocked_songs: rows.count { |r| r[:unlocked_count].positive? },
          unlocked_clips: @lib.liked.count { |c| c["is_download_unlocked"] },
          downloaded: rows.count { |r| r[:downloaded] },
          stemmed: rows.count { |r| r[:stemmed] },
          need_unlock: rows.count { |r| r[:unlocked_count].zero? },
          missing_download: rows.count { |r| r[:unlocked_count].positive? && !r[:downloaded] },
          missing_stems: rows.count { |r| r[:downloaded] && !r[:stemmed] },
          instrumentals: rows.count { |r| r[:instrumental] },
          clips_total: @lib.clips.size,
          playlist_count: @lib.playlists.size
        }
      end

      # Genre tags across liked songs: tag => number of songs carrying it.
      def genre_rollup(rows)
        rows.each_with_object(Hash.new(0)) { |r, h| r[:genres].each { |g| h[g] += 1 } }
            .sort_by { |_, n| -n }
            .to_h
      end

      def playlist_rows
        @lib.playlists.values.map do |pl|
          {
            id: pl[:id],
            clip_count: pl[:clip_ids].size,
            in_export: pl[:member_clip_ids].size,
            liked: pl[:liked_members],
            members: pl[:members].map do |c|
              { id: c["id"], title: c["title"], liked: c["is_liked"],
                song: Triptych::Suno::Library.song_slug(c["title"]) }
            end
          }
        end
      end
    end
  end
end
