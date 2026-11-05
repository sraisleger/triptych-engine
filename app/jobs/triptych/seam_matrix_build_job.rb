module Triptych
  class SeamMatrixBuildJob < ApplicationJob
    queue_as :default

    def perform(limit: nil, relation: nil)
      results = Triptych::Analysis::SeamMatrixBuilder.build(limit:, relation:)
      Rails.logger.info("SeamMatrixBuilder: #{results[:built]} built, #{results[:skipped]} skipped, #{results[:errors].size} errors")
      results
    end
  end
end
