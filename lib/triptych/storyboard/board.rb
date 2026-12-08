# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Storyboard
    # One realm's complete seventeen-song dream-map. A Board is content, not
    # playback order: scenes are keyed by song and the Sequence projection is
    # derived later from whichever soundtrack lane is selected.
    #
    #   frmt      → "board"
    #   parent_id → soundtrack lane id (nullable)
    #   data      → realm, aspect, lyric_influence, key_art_path, style_bible
    class Board < ::Obj
      REALMS = %w[meantime blind_love_atheist entropy_and_atrophy].freeze
      ASPECTS = %w[9:16 16:9 1:1 4:5].freeze
      LYRIC_INFLUENCES = %w[off themes lines full].freeze

      data_attr :realm
      data_attr :aspect, default: "9:16"
      data_attr :lyric_influence, default: "off"
      data_attr :key_art_path
      data_attr :style_bible, default: {}

      validate :realm_in_vocabulary
      validate :aspect_in_vocabulary
      validate :lyric_influence_in_vocabulary

      scope :for_realm, ->(realm) { active.where("json_extract(data, '$.realm') = ?", realm.to_s) }

      def anchors
        Anchor.active.where(parent_id: id).ordered
      end

      def scenes
        Scene.active.where(parent_id: id).ordered
      end

      def scene_for(song_key)
        scenes.detect { |scene| scene.song_key == song_key.to_s }
      end

      def lane
        Triptych::Playlists::Lane.find_by(id: parent_id) if parent_id.present?
      end

      def key_art_url
        path = key_art_path.presence || default_key_art_path
        path.present? ? "/#{path}" : nil
      end

      def effective_lyric_influence
        lyric_influence.presence || "off"
      end

      private

      def default_key_art_path
        case realm
        when "meantime" then "assets/LAB/meantime.png"
        when "blind_love_atheist" then "assets/LAB/blind_love_atheist.png"
        when "entropy_and_atrophy" then "assets/LAB/entropy_and_atrophy.png"
        end
      end

      def realm_in_vocabulary
        errors.add(:base, "realm must be one of #{REALMS.join(', ')}") unless REALMS.include?(realm.to_s)
      end

      def aspect_in_vocabulary
        errors.add(:base, "aspect must be one of #{ASPECTS.join(', ')}") unless ASPECTS.include?(aspect.to_s)
      end

      def lyric_influence_in_vocabulary
        unless LYRIC_INFLUENCES.include?(effective_lyric_influence)
          errors.add(:base, "lyric_influence must be one of #{LYRIC_INFLUENCES.join(', ')}")
        end
      end
    end
  end
end
