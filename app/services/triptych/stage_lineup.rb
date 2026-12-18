# frozen_string_literal: true

module Triptych
  # StageLineup — resolves the fixed /trip/stage lineup from the open-ended
  # playlist lanes. The arranger keeps supporting any number of lanes; the
  # stage shows exactly: three album presets (MT / BLA / E&A), one generated
  # "custom" lane, and the listener's private favorites playlist.
  #
  # Preset identity comes from the Storyboard board realm attached to a lane,
  # falling back to a name match. Custom = the most recent generated lane
  # (a lane carrying divination provenance), or ?lane_id= when it qualifies.
  class StageLineup
    Slot = Struct.new(:key, :label, :album, :set, :lane, keyword_init: true)

    PRESETS = [
      { key: "mt",  label: "MT",  album: "Meantime",            set: "meantime",   realm: "meantime",            name: /meantime/i },
      { key: "bla", label: "BLA", album: "Blind Love Atheist",  set: "blind_love", realm: "blind_love_atheist",  name: /blind\s*love|\(bla\)/i },
      { key: "ea",  label: "E&A", album: "Entropy & Atrophy",   set: "entropy",    realm: "entropy_and_atrophy", name: /entropy|\(w?ena\)/i }
    ].freeze

    def initialize(lanes: Triptych::Playlists::Lane.active.ordered.to_a, custom_id: nil)
      @lanes = lanes
      @custom_id = custom_id.presence
    end

    # Ordered slots; `lane` is nil when a slot has nothing to play.
    def slots
      @slots ||= presets + [custom_slot, favorites_slot]
    end

    private

    def presets
      realms = Triptych::Storyboard::Board.active.each_with_object({}) { |b, h| h[b.realm] = b.parent_id }
      PRESETS.map do |p|
        lane = @lanes.find { |l| l.id == realms[p[:realm]] } || @lanes.find { |l| l.name.to_s.match?(p[:name]) }
        Slot.new(key: p[:key], label: p[:label], album: p[:album], set: p[:set], lane: lane)
      end
    end

    def custom_slot
      Slot.new(key: "custom", label: "YOU", album: "Generated for you", set: "night", lane: custom_lane)
    end

    def favorites_slot
      lane = Triptych::Feedback::Favorites.lane
      lane = nil unless lane&.items&.any?
      Slot.new(key: "favorites", label: "FAV", album: "Favorites", set: "night", lane: lane)
    rescue StandardError
      Slot.new(key: "favorites", label: "FAV", album: "Favorites", set: "night", lane: nil)
    end

    def custom_lane
      generated = @lanes.select { |l| generated?(l) }
      (@custom_id && generated.find { |l| l.id == @custom_id }) || generated.max_by(&:created_at)
    end

    def generated?(lane)
      data = lane.data.to_h
      data.present? && data["auto"] != Triptych::Feedback::Favorites::LANE_MARKER && lane.items.any?
    end
  end
end
