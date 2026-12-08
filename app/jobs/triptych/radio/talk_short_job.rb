# frozen_string_literal: true

module Triptych
  module Radio
    class TalkShortJob < ApplicationJob
      queue_as :default

      def perform(lane_id:, item_id: nil, premise: nil)
        lane = Triptych::Playlists::Lane.active.find(lane_id)
        item = lane.items.detect { |candidate| candidate.id.to_s == item_id.to_s } if item_id.present?
        brk = Triptych::Radio::Writers.talk_short!(lane, premise, item: item)
        Rails.logger.info("[Triptych::Radio::TalkShortJob] drafted talk-short #{brk.id} for lane #{lane.id}")
        brk
      end
    end
  end
end
