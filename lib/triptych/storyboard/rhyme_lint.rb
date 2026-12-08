# frozen_string_literal: true

module Triptych
  module Storyboard
    # Soft-warning linter for the concept-bible invariants. Warnings only —
    # never blockers. Rules (spec v0.1 §RhymeLint):
    #
    #   1. shared thread: another realm's scene for the same song shares no
    #      anchor/motif thread with this one
    #   2. lyric text in prompt when effective lyric influence is `off`
    #   3. entropy scene implying physical contact between the leads
    #   4. resolution keywords — no card may resolve the story
    class RhymeLint
      CONTACT_PATTERN = /\b(embrace|embracing|kiss|kissing|touching hands|holds? her|holds? him|hand in hand|in his arms|in her arms|they touch|caress)\b/i
      RESOLUTION_PATTERN = /\b(finally together|reunited|at last|the end|resolved|redemption complete|they meet|she stays|he stays|ever after)\b/i

      Warning = Struct.new(:rule, :message, keyword_init: true)

      def self.for_scene(scene)
        new(scene).warnings
      end

      def initialize(scene)
        @scene = scene
      end

      def warnings
        [shared_thread, lyric_leak, entropy_contact, resolution].compact
      end

      private

      attr_reader :scene

      def prompt_text
        [scene.intertitle, scene.motif, scene.elsewhere, scene.motion_note].compact.join(" ")
      end

      def shared_thread
        siblings = sibling_scenes
        return if siblings.empty?

        my_tags = Array(scene.motif_tags).map(&:to_s)
        return if my_tags.empty? # nothing to compare; anchor absence is a content gap not a rhyme break

        mismatched = siblings.reject do |sib|
          (Array(sib.motif_tags).map(&:to_s) & my_tags).any?
        end
        return if mismatched.empty?

        Warning.new(
          rule: "shared_thread",
          message: "no shared motif thread with #{mismatched.map { |s| s.board.realm.tr('_', ' ') }.join(', ')} — rhyme across realms needs a common object"
        )
      end

      def lyric_leak
        return unless scene.effective_lyric_influence == "off"

        lyrics = LyricsReference.for(scene.song_key)
        return unless lyrics

        text = prompt_text.downcase
        leaked = lyrics.lines.find do |line|
          words = line["text"].to_s.downcase.strip
          words.length > 12 && text.include?(words)
        end
        return unless leaked

        Warning.new(
          rule: "lyric_leak",
          message: "lyric text present in prompt fields while lyric influence is off: \"#{leaked['text'].to_s[0, 60]}\""
        )
      end

      def entropy_contact
        return unless scene.board&.realm == "entropy_and_atrophy"

        match = prompt_text.match(CONTACT_PATTERN)
        return unless match

        Warning.new(
          rule: "entropy_contact",
          message: "entropy leads never meet in flesh — prompt implies physical contact (\"#{match[0]}\"): reflections only"
        )
      end

      def resolution
        match = prompt_text.match(RESOLUTION_PATTERN)
        return unless match

        Warning.new(
          rule: "resolution",
          message: "no card may resolve the story — resolution language present (\"#{match[0]}\")"
        )
      end

      def sibling_scenes
        Board::REALMS.filter_map do |realm|
          next if realm == scene.board&.realm
          board = Board.for_realm(realm).first
          board&.scene_for(scene.song_key)
        end
      end
    end
  end
end
