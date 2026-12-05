# frozen_string_literal: true

require "digest"
require "fileutils"
require "open3"
require "pathname"
require "timeout"

module Triptych
  module Playlists
    # Waveform — on-demand ffmpeg showwavespic rendering for arranger previews,
    # adapted from the cut-export waveform treatment. Cache keys include file
    # size + mtime so replacement audio invalidates naturally.
    class Waveform
      WIDTH = 960
      HEIGHT = 96
      COLOR = "#ffb45e"
      TIMEOUT_SECONDS = 10

      def self.for_profile(profile, root: nil, cache_dir: nil)
        new(file_path: profile.file_path, root: root, cache_dir: cache_dir).call
      end

      def initialize(file_path:, root: nil, cache_dir: nil)
        @file_path = file_path.to_s
        @root = Pathname(root || default_root)
        @cache_dir = Pathname(cache_dir || @root.join("tmp/triptych_waveforms"))
      end

      def call
        return nil unless source_path && File.file?(source_path)

        FileUtils.mkdir_p(cache_dir)
        return cache_path if File.file?(cache_path)

        render
      end

      private

      attr_reader :file_path, :root, :cache_dir

      def render
        tmp_path = cache_dir.join("#{cache_key}.tmp.png")
        FileUtils.rm_f(tmp_path)
        cmd = [
          "ffmpeg", "-y", "-loglevel", "error",
          "-i", source_path.to_s,
          "-filter_complex", "showwavespic=s=#{WIDTH}x#{HEIGHT}:colors=#{COLOR}",
          "-frames:v", "1",
          tmp_path.to_s
        ]

        _out, _err, status = Timeout.timeout(TIMEOUT_SECONDS) { Open3.capture3(*cmd) }
        if status.success? && File.file?(tmp_path)
          File.rename(tmp_path, cache_path)
          cache_path
        else
          FileUtils.rm_f(tmp_path)
          nil
        end
      rescue Timeout::Error, Errno::ENOENT
        FileUtils.rm_f(tmp_path)
        nil
      end

      def source_path
        return nil if file_path.empty?

        path = Pathname(file_path)
        path = root.join(file_path) unless path.absolute?
        path.cleanpath
      end

      def cache_path
        cache_dir.join("#{cache_key}.png")
      end

      def cache_key
        stat = File.stat(source_path)
        Digest::SHA256.hexdigest([file_path, stat.size, stat.mtime.to_f].join(":"))[0, 32]
      end

      def default_root
        if defined?(::Rails) && ::Rails.respond_to?(:root) && ::Rails.root
          ::Rails.root
        else
          Dir.pwd
        end
      end
    end
  end
end
