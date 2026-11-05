require "open3"
require "fileutils"

module Triptych
  module Cuts
    class Exporter
      include Triptych::FfmpegHelper

      EXPORT_DIR = Rails.root.join("storage", "triptych", "exports").to_s
      LOUDNORM_TARGET = -14  # LUFS

      attr_reader :cut, :format, :result

      def initialize(cut:, format: :flac)
        @cut = cut
        @format = format.to_sym
        @result = nil
      end

      def call
        return { error: "cut has no events" } if cut.cut_events.empty?

        FileUtils.mkdir_p(export_dir)
        cut.update!(render_state: "rendering")

        edl = build_edl
        return { error: "EDL is empty" } if edl.empty?

        # Build ffmpeg concat filter from EDL
        output_path = render_path
        cmd = build_ffmpeg_command(edl, output_path)
        return { error: "no valid segments in EDL" } if cmd.empty?

        stdout, status = capture_ffmpeg(cmd)

        unless status.success?
          cut.update!(render_state: "failed")
          return { error: "ffmpeg failed: #{stdout}" }
        end

        # Generate waveform PNG
        waveform_path = generate_waveform(output_path)

        cut.update!(
          render_state: "ready",
          render_path: output_path,
          waveform_path: waveform_path
        )

        @result = {
          path: output_path,
          waveform: waveform_path,
          size: File.size(output_path),
          format: format
        }
      rescue => e
        cut.update!(render_state: "failed")
        { error: e.message }
      end

      def export_dir
        File.join(EXPORT_DIR, cut.id.to_s)
      end

      def render_path
        ext = case format
              when :flac then "flac"
              when :mp3 then "mp3"
              when :wav then "wav"
              else "flac"
              end
        File.join(export_dir, "cut.#{ext}")
      end

      private

      def build_edl
        events = cut.cut_events.ordered.to_a
        edl = []
        current_take = nil
        current_start = nil
        current_section = nil

        events.each do |event|
          case event.kind
          when "segment"
            if current_take.nil?
              current_take = event.take
              current_start = event.source_in || event.cut_time
              current_section = event.section_position
            end
          when "seam"
            # Close current segment
            if current_take && current_start
              edl << {
                take_id: current_take.id,
                source_in: current_start,
                source_out: event.cut_time,
                seam_id: event.seam_id
              }
            end
            # Start new segment from the seam's target take
            current_take = event.take
            current_start = event.source_in || event.cut_time
            current_section = event.section_position
          end
        end

        # Close final segment
        if current_take && current_start
          final_time = cut.duration_seconds || (current_start + 30)
          edl << {
            take_id: current_take.id,
            source_in: current_start,
            source_out: final_time,
            seam_id: nil
          }
        end

        edl
      end

      def build_ffmpeg_command(edl, output_path)
        # Build input list and filter complex
        inputs = []
        filter_parts = []
        concat_labels = []

        edl.each_with_index do |seg, i|
          take = Triptych::Take.find(seg[:take_id])
          next unless take.master_path && File.exist?(take.master_path)

          source_in = seg[:source_in] || 0
          source_out = seg[:source_out] || (source_in + 30)
          duration = source_out - source_in

          inputs << "-ss"
          inputs << source_in.to_s
          inputs << "-i"
          inputs << take.master_path

          filter_parts << "[#{i}:a]atrim=duration=#{duration.round(3)},asetpts=PTS-STARTPTS[a#{i}]"
          concat_labels << "[a#{i}]"
        end

        return [] if concat_labels.empty?

        # Build concat filter
        concat_n = concat_labels.size
        filter_complex = filter_parts.join(";") + ";" + concat_labels.join + "concat=n=#{concat_n}:v=0:a=1[loud]"
        
        # Add loudnorm
        filter_complex += ";[loud]loudnorm=I=#{LOUDNORM_TARGET}:TP=-1.5:LRA=11[out]"

        codec_args = case format
                     when :flac then ["-c:a", "flac", "-compression_level", "8"]
                     when :mp3 then ["-c:a", "libmp3lame", "-b:a", "320k"]
                     when :wav then ["-c:a", "pcm_s16le"]
                     else ["-c:a", "flac", "-compression_level", "8"]
                     end

        ["ffmpeg", "-y", "-loglevel", "error"] +
          inputs +
          ["-vn", "-filter_complex", filter_complex, "-map", "[out]"] +
          codec_args +
          [output_path]
      end

      def generate_waveform(audio_path)
        waveform_path = File.join(export_dir, "waveform.png")
        cmd = [
          "ffmpeg", "-y", "-loglevel", "error",
          "-i", audio_path,
          "-filter_complex", "showwavespic=s=800x100:colors=#a78bfa",
          "-frames:v", "1",
          waveform_path
        ]
        stdout, status = capture_ffmpeg(cmd)
        if status.success? && File.exist?(waveform_path)
          waveform_path
        else
          Rails.logger.warn("Waveform generation failed: #{stdout}")
          nil
        end
      end

      class << self
        def export(cut, format: :flac)
          new(cut:, format:).call
        end
      end
    end
  end
end
