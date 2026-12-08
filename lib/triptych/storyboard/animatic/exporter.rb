# frozen_string_literal: true

module Triptych
  module Storyboard
    module Animatic
      # Renders a scene or sequence to an MP4 animatic: still holds, slow
      # push/pull via zoompan, intertitle overlay via drawtext, soundtrack
      # audio mapped in. v1 transitions are cuts plus fade in/out at the
      # ends — dissolves are deliberately deferred (documented in tracker).
      #
      # Font decision (SB-504): system DejaVu Serif Bold is the approved
      # fallback — always present on the target hosts, license-friendly
      # (Bitstream Vera license). Realm fonts are web fonts (WOFF2), which
      # ffmpeg/freetype cannot use directly; vendoring TTFs is a later option.
      class Exporter
        include Triptych::FfmpegHelper

        FONT_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
        FPS = 24
        WIDTH = 720
        HEIGHT = 1280 # 9:16 default; plates are portrait

        # segments: array of {
        #   image_path:, duration_ms:, motion: ("hold"|"slow_push"|"slow_pull"),
        #   intertitle:, intertitle_in_ms:, intertitle_out_ms: (segment-relative)
        # }
        # audio_path: optional soundtrack file; out_path: final mp4
        def render(segments:, out_path:, audio_path: nil, progress: nil)
          raise Triptych::Error, "no segments to render" if segments.empty?

          workdir = Rails.root.join("tmp", "animatic-#{SecureRandom.hex(6)}")
          FileUtils.mkdir_p(workdir)
          parts = []
          segments.each_with_index do |seg, idx|
            part = workdir.join("seg-#{idx.to_s.rjust(3, '0')}.mp4")
            render_segment(seg, part)
            parts << part
            progress&.call((idx + 1).to_f / (segments.size + 1))
          end

          joined = workdir.join("joined.mp4")
          concat_parts(parts, joined)
          mux_audio(joined, audio_path, out_path)
          progress&.call(1.0)
          out_path
        ensure
          FileUtils.rm_rf(workdir) if workdir
        end

        # Sequence export: render each scene with its own soundtrack audio,
        # normalize every part to carry an audio stream (silent when the
        # song is missing from the lane), then concatenate. This is the
        # shuffle-5 / full-board path — per-scene renders are reused so the
        # single-scene and sequence outputs can never diverge.
        def render_sequence(scene_segments:, out_path:, progress: nil)
          raise Triptych::Error, "nothing to render" if scene_segments.empty?

          workdir = Rails.root.join("tmp", "animatic-seq-#{SecureRandom.hex(6)}")
          FileUtils.mkdir_p(workdir)
          parts = []
          scene_segments.each_with_index do |entry, idx|
            part = workdir.join("scene-#{idx.to_s.rjust(3, '0')}.mp4")
            render(segments: entry[:segments], out_path: part, audio_path: entry[:audio_path])
            ensure_audio_stream(part)
            parts << part
            progress&.call((idx + 1).to_f / (scene_segments.size + 1))
          end
          FileUtils.mkdir_p(File.dirname(out_path))
          concat_av_parts(parts, out_path)
          progress&.call(1.0)
          out_path
        ensure
          FileUtils.rm_rf(workdir) if workdir
        end

        private

        def render_segment(seg, out)
          duration_s = (seg[:duration_ms].to_f / 1000).ceil(0.1)
          frames = (duration_s * FPS).ceil
          vf = video_filter(seg, frames)
          cmd = [
            "ffmpeg", "-y", "-loglevel", "error",
            "-loop", "1", "-i", seg[:image_path].to_s,
            "-vf", vf,
            "-t", duration_s.to_s,
            "-r", FPS.to_s,
            "-pix_fmt", "yuv420p",
            "-c:v", "libx264", "-preset", "veryfast", "-crf", "23",
            out.to_s
          ]
          output, status = capture_ffmpeg(cmd, timeout: 180)
          raise Triptych::Error, "segment render failed: #{output.to_s[-300..]}" unless status.success?
        end

        def video_filter(seg, frames)
          zoom = case seg[:motion]
          when "slow_push" then "zoompan=z='1+0.15*on/#{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=#{frames}:s=#{WIDTH}x#{HEIGHT}:fps=#{FPS}"
          when "slow_pull" then "zoompan=z='1.15-0.15*on/#{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=#{frames}:s=#{WIDTH}x#{HEIGHT}:fps=#{FPS}"
          else "zoompan=z='1.0':d=#{frames}:s=#{WIDTH}x#{HEIGHT}:fps=#{FPS}"
          end
          chain = ["scale=#{WIDTH}:#{HEIGHT}:force_original_aspect_ratio=increase,crop=#{WIDTH}:#{HEIGHT}", zoom]
          if seg[:intertitle].present?
            chain.concat(drawtext_filters(seg, frames))
          end
          chain.join(",")
        end

        # Intertitles are wrapped into short lines and rendered one drawtext
        # per line so every line is individually centered — drawtext only
        # centers the whole block otherwise. Silent-film cards want per-line
        # centering.
        def drawtext_filters(seg, frames)
          lines = wrap_intertitle(seg[:intertitle].to_s)
          in_f = seg[:intertitle_in_ms] ? (seg[:intertitle_in_ms].to_f / 1000 * FPS).round : 0
          out_f = seg[:intertitle_out_ms] ? (seg[:intertitle_out_ms].to_f / 1000 * FPS).round : frames
          line_h = 46
          y0 = 0.80 * HEIGHT - ((lines.size - 1) * line_h / 2.0)
          lines.each_with_index.map do |line, idx|
            text = line.gsub("\\", "\\\\").gsub(":", "\\:").gsub("'", "\u2019").gsub("%", "\\%")
            y = (y0 + idx * line_h).round
            "drawtext=fontfile=#{FONT_PATH}:text='#{text}':fontsize=32:fontcolor=white:borderw=2:bordercolor=black:x=(w-text_w)/2:y=#{y}:enable='between(n,#{in_f},#{out_f})'"
          end
        end

        def wrap_intertitle(text, width: 30)
          words = text.split(/\s+/)
          lines = []
          current = +""
          words.each do |word|
            candidate = current.empty? ? word : "#{current} #{word}"
            if candidate.length > width && !current.empty?
              lines << current
              current = +word
            else
              current = candidate
            end
          end
          lines << current unless current.empty?
          lines.presence || [text]
        end

        def concat_parts(parts, out)
          list = out.sub_ext(".txt")
          File.write(list, parts.map { |p| "file '#{p}'" }.join("\n"))
          cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", list.to_s, "-c", "copy", out.to_s]
          output, status = capture_ffmpeg(cmd)
          raise Triptych::Error, "concat failed: #{output.to_s[-300..]}" unless status.success?
        end

        # Concat demuxer with stream copy only works when every part has the
        # same stream shape; parts rendered without audio get a silent AAC
        # track injected here so sequence concat never fails on mismatches.
        def ensure_audio_stream(part)
          probe = `ffprobe -v error -select_streams a -show_entries stream=codec_type -of csv "#{part}"`
          return if probe.include?("audio")

          tmp = part.sub_ext(".withaudio.mp4")
          dur = `ffprobe -v error -show_entries format=duration -of csv=p=0 "#{part}"`.to_f
          cmd = [
            "ffmpeg", "-y", "-loglevel", "error",
            "-i", part.to_s, "-f", "lavfi", "-i", "anullsrc=r=44100:cl=stereo",
            "-c:v", "copy", "-c:a", "aac", "-b:a", "160k", "-shortest", tmp.to_s
          ]
          output, status = capture_ffmpeg(cmd)
          raise Triptych::Error, "silent-audio mux failed: #{output.to_s[-300..]}" unless status.success?
          FileUtils.mv(tmp, part)
        end

        # Audio-bearing parts must be re-encoded on concat: stream-copying
        # concatenated AAC/h264 segments produces timestamp gaps at the seams.
        def concat_av_parts(parts, out_path)
          inputs = parts.flat_map { |p| ["-i", p.to_s] }
          filter = parts.each_index.map { |i| "[#{i}:v][#{i}:a]" }.join + "concat=n=#{parts.size}:v=1:a=1[v][a]"
          cmd = [
            "ffmpeg", "-y", "-loglevel", "error",
            *inputs,
            "-filter_complex", filter,
            "-map", "[v]", "-map", "[a]",
            "-c:v", "libx264", "-preset", "veryfast", "-crf", "23",
            "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k",
            out_path.to_s
          ]
          output, status = capture_ffmpeg(cmd, timeout: 600)
          raise Triptych::Error, "sequence concat failed: #{output.to_s[-300..]}" unless status.success?
        end

        def mux_audio(joined, audio_path, out_path)
          FileUtils.mkdir_p(File.dirname(out_path))
          if audio_path && File.exist?(audio_path.to_s)
            cmd = [
              "ffmpeg", "-y", "-loglevel", "error",
              "-i", joined.to_s, "-i", audio_path.to_s,
              "-c:v", "copy", "-c:a", "aac", "-b:a", "160k",
              "-af", "afade=t=in:st=0:d=1.5,afade=t=out:st=3:d=2",
              "-shortest", out_path.to_s
            ]
          else
            cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", joined.to_s, "-c:v", "copy", out_path.to_s]
          end
          output, status = capture_ffmpeg(cmd, timeout: 180)
          raise Triptych::Error, "mux failed: #{output.to_s[-300..]}" unless status.success?
        end
      end
    end
  end
end
