# frozen_string_literal: true

require "fileutils"
require "open3"

module Triptych
  module Storyboard
    # Normalizes uploaded plate imagery: converts to WebP with a bounded long
    # edge and renders a small thumbnail for plate stacks. Uses ImageMagick
    # `convert`, which is already available in the host environment.
    class PlateImage
      MAX_LONG_EDGE = 1440
      THUMB_LONG_EDGE = 480

      Result = Struct.new(:file_path, :thumb_path, :width, :height, keyword_init: true)

      def self.process(upload_io, original_filename:, dest_dir_relative:, root: Rails.root)
        new(upload_io, original_filename:, dest_dir_relative:, root:).call
      end

# Converts an existing local image file into the storyboard WebP+thumb pair.
# Used by plate finalization when the source already exists on disk
# (e.g. Darkroom's locally-downloaded output asset).
def self.convert_file(src_path, dest_dir_relative:, base_name:, root: Rails.root)
  dir = Pathname(root).join(dest_dir_relative)
  FileUtils.mkdir_p(dir)
  webp_rel = "#{dest_dir_relative}/#{base_name}.webp"
  thumb_rel = "#{dest_dir_relative}/#{base_name}.thumb.webp"
  webp_abs = Pathname(root).join(webp_rel)
  thumb_abs = Pathname(root).join(thumb_rel)
  instance = allocate
  instance.send(:convert, src_path.to_s, webp_abs, MAX_LONG_EDGE)
  instance.send(:convert, src_path.to_s, thumb_abs, THUMB_LONG_EDGE)
  width, height = instance.send(:dimensions, webp_abs)
  Result.new(file_path: webp_rel, thumb_path: thumb_rel, width:, height:)
end

      def initialize(upload_io, original_filename:, dest_dir_relative:, root:)
        @upload_io = upload_io
        @original_filename = original_filename.to_s
        @dest_dir_relative = dest_dir_relative
        @root = Pathname(root)
      end

      def call
        dir = @root.join(@dest_dir_relative)
        FileUtils.mkdir_p(dir)
        base = "#{Time.current.strftime('%Y%m%d%H%M%S')}-#{slug}"
        webp_rel = "#{@dest_dir_relative}/#{base}.webp"
        thumb_rel = "#{@dest_dir_relative}/#{base}.thumb.webp"
        webp_abs = @root.join(webp_rel)
        thumb_abs = @root.join(thumb_rel)

        Tempfile.create(["plate-upload", File.extname(@original_filename)]) do |tmp|
          tmp.binmode
          tmp.write(@upload_io.read)
          tmp.flush
          convert(tmp.path, webp_abs, MAX_LONG_EDGE)
          convert(tmp.path, thumb_abs, THUMB_LONG_EDGE)
        end

        width, height = dimensions(webp_abs)
        Result.new(file_path: webp_rel, thumb_path: thumb_rel, width:, height:)
      end

      private

      def convert(src, dest, long_edge)
        _out, err, status = Open3.capture3(
          "convert", src, "-auto-orient", "-resize", "#{long_edge}x#{long_edge}>",
          "-quality", "85", dest.to_s
        )
        raise ArgumentError, "image conversion failed: #{err.presence || 'unknown image'}" unless status.success? && File.exist?(dest)
      end

      def dimensions(path)
        out, _err, status = Open3.capture3("identify", "-format", "%w %h", path.to_s)
        return [nil, nil] unless status.success?
        out.split.map(&:to_i)
      end

      def slug
        File.basename(@original_filename, ".*").gsub(/[^a-zA-Z0-9\-_]/, "-").presence || "plate"
      end
    end
  end
end
