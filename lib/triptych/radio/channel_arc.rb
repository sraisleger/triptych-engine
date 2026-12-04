# frozen_string_literal: true

module Triptych
  module Radio
    # ChannelArc — the playlist as a dramatic arc. The same act structure as
    # narrative scenes (see docs/NARRATIVE.md), applied to item positions.
    # Deterministic, cheap, and good enough for radio color. A real arc
    # optimizer informed by ratings data is a later refinement (spec v0.3 §B2).
    module ChannelArc
      SCENE_PHASES = %w[opening rising_action midpoint climax falling_action resolution].freeze

      # Position (0-based) within a lane of `count` items → act-phase name.
      def self.phase_for(index, count)
        return "opening" if count.to_i <= 0

        frac = index.to_f / count
        SCENE_PHASES[[(frac * SCENE_PHASES.size).floor, SCENE_PHASES.size - 1].min]
      end

      # lane → { item_id => phase } for every item in playback order.
      def self.for(lane)
        items = lane.items
        items.each_with_index.to_h { |item, idx| [item.id, phase_for(idx, items.size)] }
      end
    end
  end
end
