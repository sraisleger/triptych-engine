# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Lyrics
    # Root lyric document bridged onto VAMP's `objs` table.
    #
    # Supports Work-scoped versioning:
    #   - `canonical`: authoritative lyric sheet for a `Triptych::Work` (max 1 per work)
    #   - `alt`: alternate version (e.g. gender-alignment, POV swap, radio edit)
    #   - `ext`: extended version with additional/expanded sections
    #   - `draft`: exploratory working draft
    class Document < ::Obj
      VERSION_ORDER = { "canonical" => 0, "alt" => 1, "ext" => 2, "draft" => 3 }.freeze

      attr_reader :hydrated_sections, :hydrated_links, :nodes_by_id

      data_attr :variant_kind, default: nil
      data_attr :target_gender, default: nil
      data_attr :take_id, default: nil
      data_attr :narrative_scene_id, default: nil
      data_attr :prompt_preset_id, default: nil
      data_attr :theme_tags, default: []
      data_attr :bpm, default: nil
      data_attr :musical_key, default: nil
      data_attr :meter, default: "4/4"
      data_attr :section_count, default: 0
      data_attr :line_count, default: 0
      data_attr :word_count, default: 0
      data_attr :last_analyzed_hash, default: nil

      settings_attr :stance_metadata, default: {}
      settings_attr :active_controls, default: {}

      before_validation :ensure_document_defaults
      validate :validate_version_kind

      class << self
        def for_work(work_or_id)
          wid = extract_work_id(work_or_id)
          return none unless wid

          active.where(owner_id: wid.to_s).to_a.sort_by do |doc|
            [VERSION_ORDER.fetch(doc.version_kind, 9), -(doc.updated_at&.to_i || 0)]
          end
        end

        def canonical_for(work_or_id)
          wid = extract_work_id(work_or_id)
          return nil unless wid

          active.where(owner_id: wid.to_s, frmt: "canonical").order(updated_at: :desc).first
        end

        def alt_versions_for(work_or_id)
          wid = extract_work_id(work_or_id)
          return [] unless wid

          active.where(owner_id: wid.to_s, frmt: "alt").order(updated_at: :desc).to_a
        end

        def ext_version_for(work_or_id)
          wid = extract_work_id(work_or_id)
          return nil unless wid

          active.where(owner_id: wid.to_s, frmt: "ext").order(updated_at: :desc).first
        end

        private

        def extract_work_id(work_or_id)
          return nil if work_or_id.nil?

          work_or_id.respond_to?(:id) ? work_or_id.id : work_or_id
        end
      end

      def work_id
        owner_id&.to_i
      end

      def work_id=(val)
        self.owner_id = val ? val.to_s : nil
      end

      def work
        return nil unless owner_id && defined?(Triptych::Work)

        Triptych::Work.find_by(id: owner_id.to_i)
      rescue StandardError
        nil
      end

      def source_document_id
        alt_id
      end

      def source_document_id=(val)
        self.alt_id = val
      end

      def version_kind
        frmt.presence || "draft"
      end

      def version_kind=(val)
        self.frmt = val.to_s.downcase
      end

      def canonical? = version_kind == "canonical"
      def alt?       = version_kind == "alt"
      def ext?       = version_kind == "ext"
      def draft?     = version_kind == "draft"

      def title
        name.presence || "Untitled Lyric"
      end

      def title=(val)
        self.name = val.to_s
      end

      # Atomically promotes this document to the `canonical` version for its
      # `Work`, demoting any previous canonical document to `draft` and syncing
      # `theme_tags` onto `Triptych::Work#tags`.
      def promote_to_canonical!
        transaction do
          if owner_id.present?
            self.class.active
                .where(owner_id: owner_id, frmt: "canonical")
                .where.not(id: id)
                .find_each { |prev| prev.update!(frmt: "draft") }
          end
          self.version_kind = "canonical"
          save!
          sync_work_tags!
        end
        self
      end

      def sync_work_tags!
        return unless canonical? && owner_id.present?
        return unless defined?(Triptych::Work)
        return unless Triptych::Work.connection.data_source_exists?("triptych_works")

        w = Triptych::Work.find_by(id: owner_id.to_i)
        return unless w

        existing = Array(w.tags)
        merged = (existing + Array(theme_tags)).map(&:to_s).reject(&:empty?).uniq
        w.update!(tags: merged) if merged != existing
      rescue StandardError
        nil
      end

      # Hydrates the entire 4-level Document → Section → Line → Word hierarchy
      # plus all Link edges in exactly 2 indexed SQL queries (`group_id` + `parent_id`).
      def hydrate_tree!
        nodes = ::Obj.active.where(group_id: id).ordered.to_a
        @nodes_by_id = nodes.each_with_object({ id => self }) { |n, h| h[n.id] = n }

        secs  = nodes.select { |n| n.is_a?(Section) }
        lines = nodes.select { |n| n.is_a?(Line) }
        words = nodes.select { |n| n.is_a?(Word) }

        words_by_line = words.group_by(&:parent_id)
        lines.each { |ln| ln.hydrated_words = words_by_line[ln.id] || [] }

        lines_by_sec = lines.group_by(&:parent_id)
        secs.each { |sc| sc.hydrated_lines = lines_by_sec[sc.id] || [] }

        @hydrated_sections = secs
        @hydrated_links = Link.active.where(parent_id: id).ordered.to_a
        self
      end

      def sections
        hydrate_tree! unless @hydrated_sections
        @hydrated_sections
      end

      def links
        hydrate_tree! unless @hydrated_links
        @hydrated_links
      end

      def all_words
        sections.flat_map { |s| s.lines.flat_map(&:words) }
      end

      def all_lines
        sections.flat_map(&:lines)
      end

      def gendered_words
        all_words.select(&:gendered?)
      end

      def parse_content!(raw_text = content)
        DocumentParser.parse_into!(self, raw_text.to_s)
      end

      def to_markdown
        secs = sections
        return content.to_s if secs.empty?

        secs.map do |sec|
          body = sec.lines.map(&:text).join("\n")
          "[#{sec.label}]\n#{body}"
        end.join("\n\n")
      end

      # Computes downstream rhyme/motif impact if a given Word or Line changes.
      def cascade_impact_for(node_id)
        hydrate_tree! unless @hydrated_links
        connected = @hydrated_links.select { |lk| lk.src_id == node_id || lk.dst_id == node_id }
        connected.map do |lk|
          other_id = lk.src_id == node_id ? lk.dst_id : lk.src_id
          other = @nodes_by_id[other_id]
          {
            link_id: lk.id,
            kind: lk.kind,
            other_id: other_id,
            other_type: other&.class&.name&.split("::")&.last,
            other_text: other.respond_to?(:surface) ? other.surface : other&.content,
            note: lk.note
          }
        end
      end

      private

      def ensure_document_defaults
        self.frmt = "draft" if frmt.nil? || frmt.to_s.empty?
        self.status = "draft" if status.nil? || status.to_s.empty?
      end

      def validate_version_kind
        return if VERSION_KINDS.include?(version_kind)

        errors.add(:frmt, "must be one of #{VERSION_KINDS.join(', ')}")
      end
    end
  end
end
