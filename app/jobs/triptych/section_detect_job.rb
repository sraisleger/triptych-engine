require "open3"

module Triptych
  class SectionDetectJob < ApplicationJob
    queue_as :default

    def perform(take_id = nil, limit: nil)
      if take_id
        take = Triptych::Take.find(take_id)
        result = Triptych::Analysis::SectionDetector.detect(take)
        logger.info "SectionDetect: Take #{take.id} — #{result[:sections]} sections (#{result[:error] || 'ok'})"
        return result
      end

      detector = Triptych::Analysis::SectionDetector
      scope = detector.pending_takes
      scope = scope.limit(limit) if limit

      total = scope.count
      logger.info "SectionDetect: Batch starting — #{total} takes pending"

      success = 0
      failed = 0
      errors = []

      scope.find_each.with_index do |take, i|
        result = detector.detect(take)
        if result[:error]
          failed += 1
          errors << { take_id: take.id, med_entry_id: take.med_entry_id, error: result[:error] }
        else
          success += 1
        end

        logger.info "SectionDetect: [#{i + 1}/#{total}] Take #{take.med_entry_id} — #{result[:sections]} sections (#{result[:error] || 'ok'})"
      end

      logger.info "SectionDetect: Batch complete — #{success} ok, #{failed} failed"
      { success: success, failed: failed, errors: errors }
    end
  end
end
