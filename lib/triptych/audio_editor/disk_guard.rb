# frozen_string_literal: true

require "open3"

module Triptych
  module AudioEditor
    # Refuses writes that would push the disk below MIN_FREE_BYTES.
    module DiskGuard
      BYTES_PER_SEC = { "mp3" => 40_000, "flac" => 110_000, "wav" => 176_400 }.freeze

      class InsufficientSpace < StandardError; end

      module_function

      def free_bytes(path = Triptych::AudioEditor.root)
        out, status = Open3.capture2("df", "-Pk", path.to_s)
        return nil unless status.success?

        out.lines.last.to_s.split[3].to_i * 1024
      rescue Errno::ENOENT
        nil
      end

      def estimate(duration_sec, format)
        (duration_sec.to_f * BYTES_PER_SEC.fetch(format.to_s, BYTES_PER_SEC["wav"])).ceil
      end

      def ensure_room!(needed_bytes, path = Triptych::AudioEditor.root)
        free = free_bytes(path)
        return true if free.nil?

        if free - needed_bytes < Triptych::AudioEditor::MIN_FREE_BYTES
          raise InsufficientSpace,
                "not enough disk space: #{free / 1_048_576} MB free, need ~#{needed_bytes / 1_048_576} MB plus " \
                "#{Triptych::AudioEditor::MIN_FREE_BYTES / 1_048_576} MB reserve"
        end
        true
      end
    end
  end
end
