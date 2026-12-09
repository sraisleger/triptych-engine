# frozen_string_literal: true

require "yaml"

module Triptych
  module Storyboard
    # Idempotently materializes the dream-map YAML seed files into Obj-backed
    # storyboard records. Missing soundtrack material is reported as coverage
    # warnings, never as a seeding failure.
    class Seed
      SEED_DIR = Triptych::Engine.root.join("data/storyboard")
      REALMS = Board::REALMS.freeze

      attr_reader :warnings, :stats

      def initialize(seed_dir: SEED_DIR, realms: REALMS)
        @seed_dir = Pathname.new(seed_dir)
        @realms = Array(realms).map(&:to_s)
        @warnings = []
        @stats = Hash.new(0)
      end

      def call
        @realms.each { |realm| seed_realm(realm) }
        self
      end

      private

      def seed_realm(realm)
        path = seed_path_for(realm)
        raise ArgumentError, "missing storyboard seed file for realm '#{realm}' in #{@seed_dir}" unless path

        data = YAML.safe_load(path.read, permitted_classes: [Symbol], aliases: false)
        board_data = data.fetch("board")
        lane = Triptych::Playlists::Lane.active.find_by(name: board_data["lane_name"])
        warnings << "#{realm}: soundtrack lane '#{board_data['lane_name']}' not found" unless lane

        board = Board.for_realm(realm).first || Board.new
        board.name = board_data["name"]
        board.frmt = "board"
        board.parent_id = lane&.id
        board.realm = realm
        board.aspect = board_data["aspect"]
        board.lyric_influence = board_data["lyric_influence"]
        board.key_art_path = board_data["key_art_path"]
        board.status ||= "active"
        board.save!
        stats[:boards] += 1

        seed_anchors(board, data.fetch("anchors", []))
        seed_scenes(board, data.fetch("scenes", []), lane)
        validate_lane_coverage(board, lane)
      end

      # Resolves the seed file for a realm tolerantly: accepts .yml/.yaml and
      # hyphenated or underscored separators (blind_love_atheist.yml,
      # blind-love-atheist.yaml, etc).
      def seed_path_for(realm)
        normalized = realm.to_s.tr("-", "_")
        @seed_dir.children.detect do |child|
          next false unless %w[.yml .yaml].include?(child.extname)
          child.basename(child.extname).to_s.tr("-", "_") == normalized
        end
      end

      def seed_anchors(board, anchors)
        anchors.each do |anchor_data|
          anchor = board.anchors.detect { |a| a.name == anchor_data["name"] } || Anchor.new(parent_id: board.id)
          anchor.name = anchor_data["name"]
          anchor.frmt = anchor_data["kind"]
          anchor.locked = anchor_data["locked"]
          anchor.prompt_fragment = anchor_data["prompt_fragment"]
          anchor.status ||= "active"
          anchor.save!
          stats[:anchors] += 1
        end
      end

      def seed_scenes(board, scenes, lane)
        scenes.each_with_index do |scene_data, idx|
          scene = board.scene_for(scene_data["song_key"]) || Scene.new(parent_id: board.id)
          scene.name = scene_data["title"]
          scene.frmt = "scene"
          scene.seq = idx + 1
          scene.song_key = scene_data["song_key"]
          scene.intertitle = scene_data["intertitle"]
          scene.motif = scene_data["motif"]
          scene.motif_tags = scene_data["motif_tags"]
          scene.elsewhere = scene_data["elsewhere"]
          scene.transition = scene_data["transition"]
          scene.motion_note = scene_data["motion_note"]
          scene.status ||= "active"
          scene.save!
          stats[:scenes] += 1
          ensure_default_frame(scene, lane)
        end
      end

      def ensure_default_frame(scene, lane)
        return if scene.frames.any?

        item = lane_items_by_song_key(lane)[scene.song_key] if lane
        duration_ms = duration_ms_for(item)
        frame = Frame.new(parent_id: scene.id)
        frame.name = "Full-song hold"
        frame.frmt = "still"
        frame.status = "draft"
        frame.seq = 1
        frame.in_ms = 0
        frame.out_ms = duration_ms
        frame.transition = scene.transition.presence || "cut"
        frame.motion = scene.motion_note.presence || "still"
        frame.caption = scene.intertitle
        frame.save!

        plate = Plate.new(parent_id: frame.id)
        plate.name = "Held frame"
        plate.frmt = "stub"
        plate.status = "ready"
        plate.prompt = scene.motif
        plate.aspect = scene.board&.aspect || "9:16"
        plate.lyric_influence = scene.effective_lyric_influence
        plate.save!
        frame.update!(active_plate_id: plate.id)
        stats[:frames] += 1
        stats[:plates] += 1
      end

      def lane_items_by_song_key(lane)
        @lane_items_by_song_key ||= {}
        @lane_items_by_song_key[lane.id] ||= lane.items.active.to_a.index_by do |item|
          Triptych::Radio::SongKey.for(item)
        end
      end

      def duration_ms_for(item)
        return nil unless item

        profile = item.live_profile
        duration = profile&.source_meta&.dig("duration_sec") || item.snapshot["duration_sec"]
        duration.present? ? (duration.to_f * 1000).round : nil
      end

      def validate_lane_coverage(board, lane)
        return unless lane

        lane_keys = lane_items_by_song_key(lane).keys
        board.scenes.each do |scene|
          next if lane_keys.include?(scene.song_key)

          warnings << "#{board.realm}: no lane item for '#{scene.song_key}'"
        end
      end

      class << self
        def call(**kwargs)
          new(**kwargs).call
        end
      end
    end
  end
end
