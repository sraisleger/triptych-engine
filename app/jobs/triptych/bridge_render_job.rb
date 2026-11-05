module Triptych
  class BridgeRenderJob < ApplicationJob
    queue_as :default

    def perform(seam_id)
      seam = Triptych::Seam.find(seam_id)
      result = Triptych::Render::BridgeRenderer.render(seam)
      Rails.logger.info("BridgeRenderJob seam ##{seam_id}: #{result[:path] ? 'OK' : 'FAILED'} (#{result[:error] || 'done'})")
      result
    rescue ActiveRecord::RecordNotFound
      Rails.logger.warn("BridgeRenderJob: seam ##{seam_id} not found")
    end
  end
end
