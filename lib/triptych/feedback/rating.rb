# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Feedback
    # One listener feedback act on a playlist item (or, later, a radio break),
    # bridged onto `objs`. Append-only event log: each act creates a row;
    # queries supersede by `created_at`.
    #
    #   parent_id → playlist item id (Triptych::Playlists::Item)
    #   data      → rating, lane_id, audio_profile_id, at_seconds,
    #               heard_seconds, heard_pct, completed, affect[], source
    #
    # Explicit acts carry `rating` (up/down/fav). Implicit acts (completion /
    # early skip telemetry) carry `rating: nil` plus heard_* fields — influential,
    # not determinative; weighting emerges from data (spec v0.3 §v2).
    class Rating < ::Obj
      RATINGS = %w[up down fav].freeze

      # Valence-neutral affect vocabulary — ONE dropdown of 8 (spec v0.3 §v2).
      # Key = stored token; emoji + label are presentation.
      AFFECTS = {
        "moved"     => { emoji: "😢", label: "moved" },
        "serene"    => { emoji: "😌", label: "serene" },
        "charged"   => { emoji: "🤘", label: "charged" },
        "joyful"    => { emoji: "😊", label: "joyful" },
        "nostalgic" => { emoji: "🥹", label: "nostalgic" },
        "defiant"   => { emoji: "😤", label: "defiant" },
        "drifting"  => { emoji: "😶‍🌫️", label: "drifting" },
        "intense"   => { emoji: "🫀", label: "intense" }
      }.freeze

      data_attr :lane_id
      data_attr :audio_profile_id
      data_attr :at_seconds
      data_attr :heard_seconds
      data_attr :heard_pct
      data_attr :affect, default: []
      data_attr :source, default: "explicit"

      scope :explicit, -> { active.where("json_extract(data, '$.rating') IS NOT NULL") }
      scope :favs,     -> { active.where("json_extract(data, '$.rating') = ?", "fav") }
      scope :for_item, ->(item_id) { active.where(parent_id: item_id.to_s) }

      validate :rating_in_vocabulary
      validate :affect_in_vocabulary

      def item
        Triptych::Playlists::Item.find_by(id: parent_id)
      end

      def rating
        read_data("rating")
      end

      def rating=(val)
        write_data("rating", val.nil? ? nil : val.to_s)
      end

      def completed?
        read_data("completed") == true
      end

      def completed=(val)
        write_data("completed", val == true || val == "true")
      end

      def explicit?
        rating.present?
      end

      def fav?
        rating == "fav"
      end

      def self.record!(item:, rating: nil, affect: [], lane_id: nil, at_seconds: nil,
                       heard_seconds: nil, heard_pct: nil, completed: nil, source: nil,
                       listener_id: nil)
        create!(
          parent_id: item.id,
          name: [item.name, rating || "implicit"].compact.join(" · "),
          data: {
            "rating" => rating&.to_s,
            "lane_id" => lane_id&.to_s,
            "audio_profile_id" => item.audio_profile_id,
            "file_path" => item.file_path,
            "song_title" => item.snapshot["title"],
            "at_seconds" => at_seconds&.to_f,
            "heard_seconds" => heard_seconds&.to_f,
            "heard_pct" => heard_pct&.to_f,
            "completed" => completed == true,
            "affect" => Array(affect).map(&:to_s),
            "source" => source || (rating.present? ? "explicit" : "implicit"),
            "listener_id" => listener_id
          }.compact
        )
      end

      # Latest explicit rating per item id — the "ratings map" for the radio UI.
      # Returns { item_id => row_hash }. `listener:` is the multi-listener seam
      # (LFB-202): nil today — queries are shaped as if a scope will appear.
      def self.current_map(listener: nil)
        rows = explicit
        rows = rows.where("json_extract(data, '$.listener_id') = ?", listener.to_s) if listener
        rows.order(:created_at).each_with_object({}) do |row, map|
          map[row.parent_id] = {
            "rating" => row.rating,
            "affect" => row.affect,
            "at_seconds" => row.at_seconds,
            "updated_at" => row.created_at&.iso8601
          }
        end
      end

      private

      def rating_in_vocabulary
        return if rating.nil?
        return if RATINGS.include?(rating)

        errors.add(:base, "rating must be one of #{RATINGS.join(', ')}")
      end

      def affect_in_vocabulary
        unknown = Array(affect) - AFFECTS.keys
        return if unknown.empty?

        errors.add(:base, "unknown affect tags: #{unknown.join(', ')}")
      end
    end
  end
end
