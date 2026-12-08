# frozen_string_literal: true

module Triptych
  module Storyboard
    # Composes a plate-generation prompt from transparent parts: realm style
    # bible + locked anchor fragments + the scene's visual motif + aspect /
    # palette constraints. Lyric influence is a dial — `off` means no lyric
    # content enters the prompt at all — and every lyric line used is returned
    # for Plate provenance.
    class PromptComposer
      INFLUENCES = Board::LYRIC_INFLUENCES.freeze

      Result = Struct.new(:prompt, :negative_prompt, :parts, :lyric_influence, :lyric_lines_used, keyword_init: true)

      def initialize(scene:, frame: nil, timing: nil)
        @scene = scene
        @frame = frame
        @timing = timing
        @board = scene.board
      end

      def call
        influence = effective_influence
        lines_used = lyric_lines(influence)
        parts = {
          "style_bible" => style_bible,
          "anchors" => anchor_fragment,
          "motif" => @scene.motif.to_s,
          "format" => format_line,
          "lyrics" => (lines_used.any? ? lines_used.join("\n") : nil)
        }.compact

        prompt = [
          style_bible,
          anchor_fragment,
          @scene.motif.to_s,
          lyric_prompt_segment(influence, lines_used),
          format_line
        ].compact.reject(&:empty?).join(" ")

        Result.new(
          prompt: prompt.squeeze(" ").strip,
          negative_prompt: negative_prompt,
          parts:,
          lyric_influence: influence,
          lyric_lines_used: lines_used
        )
      end

      def effective_influence
        @scene.effective_lyric_influence
      end

      private

      def style_bible
        case @board&.realm
        when "meantime"
          "Silent film still, sepia and amber on dark brown, sun-bleached canyon western town, bone-dry light, painted intertitle era."
        when "blind_love_atheist"
          "Silent film still, indigo and purple with pocket-watch gold, rain-slicked New Orleans afterlife, astral second-line mourning."
        when "entropy_and_atrophy"
          "Silent film still, green-grey and acid lime on concrete, endless fluorescent office, oxidized institutional dread."
        else
          "Silent film still."
        end
      end

      def anchor_fragment
        fragments = @board&.anchors&.select(&:locked)&.map(&:prompt_fragment)&.compact || []
        return nil if fragments.empty?
        "Recurring elements: #{fragments.join('; ')}."
      end

      def format_line
        aspect = @board&.aspect || "9:16"
        "Vertical #{aspect} composition, one strong held frame, no text overlay, no captions, no watermark."
      end

      def negative_prompt
        base = ["text overlay", "subtitles", "watermark", "logo", "modern clothing"]
        base << "physical contact" if @board&.realm == "entropy_and_atrophy"
        base.join(", ")
      end

      def lyric_lines(influence)
        return [] if influence == "off"
        reference = LyricsReference.for(@scene.song_key)
        return [] unless reference

        case influence
        when "themes"
          reference.themes.map { |t| "theme: #{t}" }
        when "lines"
          overlapping_lines
        when "full"
          reference.lines.map { |l| l["text"] }
        else
          []
        end
      end

      def overlapping_lines
        return [] unless @timing && @frame&.in_ms && @frame&.out_ms
        @timing.lines.select do |line|
          line["start_ms"] < @frame.out_ms.to_i && line["end_ms"] > @frame.in_ms.to_i
        end.map { |l| l["text"] }.compact
      end

      def lyric_prompt_segment(influence, lines)
        return nil if lines.empty?
        case influence
        when "themes" then "Emotional weather: #{lines.join(', ')}."
        when "lines", "full" then "Atmosphere drawn from lyric weather, never illustrating literally: #{lines.first(6).join(' / ')}."
        end
      end
    end
  end
end
