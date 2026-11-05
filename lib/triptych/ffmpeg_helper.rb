require "open3"
require "timeout"

module Triptych
  module FfmpegHelper
    DEFAULT_TIMEOUT = 120
    MAX_RETRIES = 1
    RETRY_DELAY = 2

    def capture_ffmpeg(cmd, timeout: DEFAULT_TIMEOUT)
      attempts = 0
      begin
        Timeout.timeout(timeout) do
          Open3.capture2e(*cmd)
        end
      rescue Timeout::Error
        Rails.logger.error("Triptych: ffmpeg timed out after #{timeout}s: #{cmd.first(3).join(' ')}")
        ["ffmpeg timed out after #{timeout}s", OpenStruct.new(success?: false)]
      rescue => e
        attempts += 1
        if attempts <= MAX_RETRIES
          Rails.logger.warn("Triptych: ffmpeg retry #{attempts}/#{MAX_RETRIES} after error: #{e.message}")
          sleep RETRY_DELAY
          retry
        end
        raise
      end
    end
  end
end
