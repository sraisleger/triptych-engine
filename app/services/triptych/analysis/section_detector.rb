require "open3"
require "json"
require "fileutils"

module Triptych
  module Analysis
    class SectionDetector
      def detect_script
        Triptych.config.detect_script
      end

      def output_dir
        Triptych.config.section_maps_dir
      end

      attr_reader :take, :results

      def initialize(take)
        @take = take
        @results = nil
      end

      def call
        return { error: "no master_path" } unless take.master_path.present?
        return { error: "no transient_map_path" } unless take.transient_map_path.present?
        return { error: "master file missing" } unless File.exist?(take.master_path)
        return { error: "transient map missing" } unless File.exist?(take.transient_map_path)

        output_path = section_map_path
        FileUtils.mkdir_p(File.dirname(output_path))

        stdout, status = Open3.capture2e(
          "python3", detect_script,
          take.master_path,
          take.transient_map_path,
          output_path
        )

        if status.success?
          @results = JSON.parse(File.read(output_path))
          persist_sections!
          take.update!(segment_status: "ready")
          { sections: @results["sections"].size, error: nil }
        else
          take.update!(segment_status: "failed")
          { sections: 0, error: stdout.strip }
        end
      rescue => e
        take.update!(segment_status: "failed") if take.persisted?
        { sections: 0, error: e.message }
      end

      def section_map_path
        File.join(output_dir, "#{take.med_entry_id}.json")
      end

      private

      def persist_sections!
        return unless @results && @results["sections"]

        take.sections.destroy_all

        @results["sections"].each do |s|
          take.sections.create!(
            position: s["position"],
            kind: s["kind"],
            label: s["label"] || s["kind"],
            start_time: s["start_time"],
            end_time: s["end_time"],
            energy: s["energy"],
            onset_density: s["onset_density"],
            vocal_present: s["vocal_present"],
            confidence: s["confidence"],
            detector_version: @results["detector_version"] || "unknown",
            fingerprint: {}
          )
        end
      end

      class << self
        def detect(take)
          new(take).call
        end

        def batch(takes)
          results = { success: 0, failed: 0, errors: [] }
          takes.find_each do |take|
            result = detect(take)
            if result[:error]
              results[:failed] += 1
              results[:errors] << { take_id: take.id, error: result[:error] }
            else
              results[:success] += 1
            end
            yield(take, result) if block_given?
          end
          results
        end

        def pending_takes
          Triptych::Take.where(segment_status: "pending")
            .where.not(transient_map_path: nil)
            .where.not(master_path: nil)
        end
      end
    end
  end
end
