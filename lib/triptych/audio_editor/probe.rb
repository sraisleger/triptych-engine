# frozen_string_literal: true

require "open3"
require "json"

module Triptych
  module AudioEditor
    # ffprobe wrapper: returns nil unless the file contains a decodable audio stream.
    module Probe
      module_function

      def call(path)
        out, status = Open3.capture2e(
          "ffprobe", "-v", "error", "-select_streams", "a:0",
          "-show_entries", "format=duration:stream=codec_type", "-of", "json", path.to_s
        )
        return nil unless status.success?

        data = JSON.parse(out)
        duration = Float(data.dig("format", "duration"), exception: false)
        return nil unless duration&.positive? && data["streams"].to_a.any?

        { duration_sec: duration.round(4) }
      rescue Errno::ENOENT, JSON::ParserError
        nil
      end
    end
  end
end
