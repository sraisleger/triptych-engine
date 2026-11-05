require 'json'

module WritersRoom
  module Engines
    module Triptych
      class ManifestParser
        attr_reader :manifest, :path

        def initialize(path_or_hash)
          if path_or_hash.is_a?(Hash)
            @manifest = path_or_hash
            @path = nil
          elsif path_or_hash.is_a?(String) && File.exist?(path_or_hash)
            @path = path_or_hash
            @manifest = JSON.parse(File.read(path_or_hash), symbolize_names: true)
          else
            @manifest = {}
            @path = nil
          end
        end

        def track_id
          @manifest[:track_id]
        end

        def title
          @manifest[:title]
        end

        def bpm
          @manifest[:bpm]
        end

        def duration_seconds
          @manifest[:duration_seconds]
        end

        def sources
          @manifest[:sources] || []
        end

        def source_ids
          sources.map { |s| s[:id] }
        end

        def sections
          @manifest[:sections] || []
        end

        def section_count
          sections.size
        end

        def section_at(index)
          sections.find { |s| s[:index] == index }
        end

        def section_by_type(type)
          sections.select { |s| s[:type] == type.to_s }
        end

        def variations
          @manifest[:variations] || []
        end

        def variation_count
          variations.size
        end

        def variation_ids
          variations.map { |v| v[:id] }
        end

        def active_variation_id
          @manifest[:active_variation_id]
        end

        def variation_by_id(id)
          variations.find { |v| v[:id] == id }
        end

        def variations_with_tag(tag)
          variations.select { |v| v[:style_tags]&.include?(tag) }
        end

        def variations_with_mood(mood)
          variations.select { |v| v[:mood_descriptors]&.include?(mood) }
        end

        def section_time_range
          return [0, 0] if sections.empty?
          [sections.first[:start_time] || 0, sections.last[:end_time] || 0]
        end

        def section_at_time(time)
          sections.find { |s| time >= s[:start_time] && time < s[:end_time] }
        end

        def summary
          {
            track_id: track_id,
            title: title,
            bpm: bpm,
            sections: section_count,
            variations: variation_count,
            sources: sources.size,
            duration: duration_seconds
          }
        end
      end
    end
  end
end
