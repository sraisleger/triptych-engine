# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Feedback
    # One full playthrough of a channel sequence (spec v0.3 §v3). Append-only:
    # each completed playthrough creates a row. No two listens are identical
    # (rendition variance now, generated breaks later) — the row captures what
    # was actually heard.
    #
    #   parent_id → lane id (Triptych::Playlists::Lane)
    #   data      → items_heard (item ids), items_total, started_at, ended_at,
    #               listener_id (nil until multi-listener — LFB-202 seam)
    class Listen < ::Obj
      data_attr :items_heard, default: []
      data_attr :items_total
      data_attr :started_at
      data_attr :ended_at
      data_attr :listener_id

      scope :for_lane, ->(lane_id) { active.where(parent_id: lane_id.to_s) }
      scope :for_listener, ->(lid) { active.where("json_extract(data, '$.listener_id') = ?", lid.to_s) }

      def lane
        Triptych::Playlists::Lane.find_by(id: parent_id)
      end

      def self.record!(lane:, items_heard:, started_at: nil, ended_at: nil, listener_id: nil)
        create!(
          parent_id: lane.id,
          name: "#{lane.name} listen · #{Time.current.strftime('%Y-%m-%d %H:%M')}",
          data: {
            "items_heard" => Array(items_heard).map(&:to_s),
            "items_total" => lane.items.count,
            "started_at" => started_at,
            "ended_at" => ended_at || Time.current.iso8601,
            "listener_id" => listener_id
          }.compact
        )
      end

      def heard_pct
        return 0.0 if items_total.to_i.zero?

        (items_heard.size / items_total.to_f).round(3)
      end
    end
  end
end
