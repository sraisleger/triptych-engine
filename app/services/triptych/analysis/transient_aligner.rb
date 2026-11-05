require "open3"
require "json"
require "fileutils"

module Triptych
  module Analysis
    class TransientAligner
      def align_script
        Triptych.config.align_script
      end

      def output_dir
        Triptych.config.alignment_output_dir
      end

      attr_reader :from_section, :to_section, :results

      def initialize(from_section:, to_section:)
        @from_section = from_section
        @to_section = to_section
        @results = nil
      end

      def call
        return { offset_ms: 0, correlation: nil, error: "missing transient map (from)" } unless from_take.transient_map_path && File.exist?(from_take.transient_map_path)
        return { offset_ms: 0, correlation: nil, error: "missing transient map (to)" } unless to_take.transient_map_path && File.exist?(to_take.transient_map_path)

        output_path = alignment_path
        FileUtils.mkdir_p(File.dirname(output_path))

        stdout, status = Open3.capture2e(
          "python3", align_script,
          from_take.transient_map_path,
          to_take.transient_map_path,
          from_section.start_time.to_s,
          to_section.start_time.to_s,
          output_path
        )

        if status.success?
          @results = JSON.parse(File.read(output_path))
          {
            offset_ms: @results["offset_ms"],
            correlation: @results["correlation"],
            coarse_peak_lag: @results["coarse_peak_lag"],
            fine_peak_lag: @results["fine_peak_lag"],
            error: nil
          }
        else
          { offset_ms: 0, correlation: nil, error: stdout.strip }
        end
      rescue => e
        { offset_ms: 0, correlation: nil, error: e.message }
      end

      def alignment_path
        File.join(output_dir, "#{from_section.id}_#{to_section.id}.json")
      end

      private

      def from_take
        from_section.take
      end

      def to_take
        to_section.take
      end

      class << self
        def align(from_section:, to_section:)
          new(from_section:, to_section:).call
        end
      end
    end
  end
end
