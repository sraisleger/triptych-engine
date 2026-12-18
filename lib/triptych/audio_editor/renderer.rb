# frozen_string_literal: true

module Triptych
  module AudioEditor
    # Executes a Render: one ffmpeg invocation per output. Each output is
    # written to a brand-new unique file (via a .part file) and registered as
    # a new Source, so renders can be re-edited but never replace anything.
    class Renderer
      include Triptych::FfmpegHelper

      CODECS = {
        "mp3" => %w[-c:a libmp3lame -q:a 2],
        "flac" => %w[-c:a flac],
        "wav" => %w[-c:a pcm_s16le]
      }.freeze
      SAMPLE_RATE = 44_100

      class RenderError < StandardError; end

      def initialize(render)
        @render = render
      end

      def run!
        format = @render.audio_format.to_s
        raise RenderError, "unsupported format: #{format}" unless CODECS.key?(format)

        outputs = @render.outputs
        sources = Triptych::AudioEditor::Source.active.where(id: outputs.flat_map { |o| o["items"].map { |i| i["source_id"] } }).index_by(&:id)
        outputs.each { |o| o["items"] = normalize_items(o["items"], sources) }

        Triptych::AudioEditor::DiskGuard.ensure_room!(
          outputs.sum { |o| Triptych::AudioEditor::DiskGuard.estimate(output_duration(o), format) }
        )

        update!(status: "running", total: outputs.size, progress: 0, error: nil)
        results = []
        outputs.each_with_index do |output, idx|
          source = render_output(output, sources, format)
          results << { "name" => source.name, "source_id" => source.id }
          update!(progress: idx + 1, results: results)
        end
        update!(status: "done")
      rescue StandardError => e
        Rails.logger.error("[Triptych::AudioEditor::Renderer] render #{@render.id} failed: #{e.class}: #{e.message}") if defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger
        update!(status: "failed", error: e.message.to_s[0, 500])
        raise unless e.is_a?(RenderError) || e.is_a?(Triptych::AudioEditor::DiskGuard::InsufficientSpace) || e.is_a?(ArgumentError)
      end

      # Builds the ffmpeg argv for one output. Public for tests.
      def self.command_for(output, sources, format, dest)
        items = output["items"]
        used = items.map { |i| i["source_id"] }.uniq
        cmd = %w[ffmpeg -nostdin -hide_banner -loglevel error -n]
        used.each { |sid| cmd += ["-i", sources.fetch(sid).absolute_path.to_s] }

        chains = items.each_with_index.map do |item, k|
          idx = used.index(item["source_id"])
          dur = item["out"] - item["in"]
          fin = item["fade_in"].to_f.clamp(0.0, dur)
          fout = item["fade_out"].to_f.clamp(0.0, dur)
          f = ["atrim=start=#{item['in']}:end=#{item['out']}", "asetpts=PTS-STARTPTS",
               "aformat=sample_rates=#{SAMPLE_RATE}:channel_layouts=stereo"]
          f << "volume=#{item['gain_db']}dB" unless item["gain_db"].to_f.zero?
          f << "afade=t=in:st=0:d=#{fin}" if fin.positive?
          f << "afade=t=out:st=#{(dur - fout).round(4)}:d=#{fout}" if fout.positive?
          "[#{idx}:a]#{f.join(',')}[a#{k}]"
        end

        graph = chains + [join_graph(items, output["crossfade"].to_f)]
        cmd + ["-filter_complex", graph.join(";"), "-map", "[out]", "-vn", "-map_metadata", "-1"] +
          CODECS.fetch(format) + ["-f", format, dest.to_s]
      end

      def self.join_graph(items, crossfade)
        n = items.size
        return "[a0]anull[out]" if n == 1
        return "#{(0...n).map { |k| "[a#{k}]" }.join}concat=n=#{n}:v=0:a=1[out]" unless crossfade.positive?

        label = "a0"
        (1...n).map do |k|
          half = ->(i) { (i["out"] - i["in"]) / 2.0 }
          d = [crossfade, half.(items[k]), half.(items[k - 1])].min.round(4)
          out = k == n - 1 ? "out" : "x#{k}"
          part = "[#{label}][a#{k}]acrossfade=d=#{d}:c1=tri:c2=tri[#{out}]"
          label = out
          part
        end.join(";")
      end

      private

      def update!(attrs)
        data_keys = %i[format progress total error results]
        status = attrs.delete(:status)
        attrs.each { |k, v| @render.write_data(k, v) if data_keys.include?(k) }
        @render.status = status if status
        @render.save!
      end

      def normalize_items(items, sources)
        items.map do |item|
          src = sources[item["source_id"]] or raise RenderError, "source #{item['source_id']} no longer exists"
          raise RenderError, "audio file missing for #{src.name}" unless src.file_present?

          dur = src.duration_sec.to_f
          i = item["in"].to_f.clamp(0.0, dur)
          o = item["out"].to_f.clamp(0.0, dur)
          raise RenderError, "empty region in #{src.name}" unless o - i >= 0.01

          item.merge("in" => i.round(4), "out" => o.round(4))
        end
      end

      def output_duration(output)
        output["items"].sum { |i| i["out"] - i["in"] }
      end

      def render_output(output, sources, format)
        dir = Triptych::AudioEditor.root.join(Triptych::AudioEditor::RENDER_DIR)
        final = Triptych::AudioEditor.unique_path(dir, output["name"], ".#{format}")
        part = Pathname("#{final}.part")
        cmd = self.class.command_for(output, sources, format, part)
        timeout = [120, (output_duration(output) * 2).ceil].max
        out, status = capture_ffmpeg(cmd, timeout: timeout)
        unless status.success? && part.file? && part.size.positive?
          FileUtils.rm_f(part)
          raise RenderError, "ffmpeg failed: #{out.to_s.strip.lines.last(3).join.strip[0, 300]}"
        end
        raise RenderError, "refusing to overwrite #{final.basename}" if final.exist?

        File.rename(part, final)
        info = Triptych::AudioEditor::Probe.call(final) or raise RenderError, "rendered file is not valid audio"
        Triptych::AudioEditor::Source.create!(
          name: output["name"].presence || "render", frmt: format, status: "ready",
          data: {
            "file_path" => final.relative_path_from(Triptych::AudioEditor.root).to_s,
            "duration_sec" => info[:duration_sec], "origin" => "render",
            "size_bytes" => final.size, "render_id" => @render.id, "markers" => []
          }
        )
      end
    end
  end
end
