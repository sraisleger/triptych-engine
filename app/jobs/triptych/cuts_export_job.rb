module Triptych
  class CutsExportJob < ApplicationJob
    queue_as :default

    def perform(cut_id, format: :flac)
      cut = Triptych::Cut.find(cut_id)
      result = Triptych::Cuts::Exporter.export(cut, format: format)
      Rails.logger.info("Cuts::Exporter cut ##{cut_id}: #{result[:path] ? 'OK' : 'FAILED'} (#{result[:error] || 'done'})")
      result
    end
  end
end
