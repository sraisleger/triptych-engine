# frozen_string_literal: true

require "yaml"

module Triptych
  module Prompts
    class ControlRegistry
      attr_reader :controls, :skill_memory

      def initialize(skill_memory: nil)
        @controls = {}
        @skill_memory = skill_memory || SkillMemory.new
      end

      def register(control_def, default_domain: nil)
        control = if control_def.is_a?(Control)
          control_def
        else
          merged = default_domain ? { domain: default_domain }.merge(control_def.transform_keys(&:to_sym)) : control_def
          Control.new(merged)
        end
        @controls[control.name] = control
      end

      def get(name)
        @controls[name.to_s]
      end

      def list
        @controls.keys
      end

      def all
        @controls.values
      end

      def find_by_tag(tag)
        sym = tag.to_sym
        @controls.select { |_, c| c.tags.include?(sym) }
      end

      def find_by_domain(domain)
        d = domain.to_s
        @controls.values.select { |c| c.domain == d }
      end

      def find_similar(query)
        q = query.to_s.downcase
        @controls.values.select do |c|
          c.name.downcase.include?(q) ||
            c.description.downcase.include?(q) ||
            c.tags.any? { |t| t.to_s.downcase.include?(q) }
        end
      end

      def all_tags
        @controls.values.flat_map(&:tags).uniq.sort
      end

      def domains
        @controls.values.map(&:domain).uniq.sort
      end

      def load_from_yaml(yaml_string, default_domain: nil)
        parsed = YAML.safe_load(yaml_string, permitted_classes: [Symbol])
        return self unless parsed

        domain = default_domain
        entries = if parsed.is_a?(Hash) && (parsed["controls"] || parsed[:controls])
          domain = (parsed["domain"] || parsed[:domain] || default_domain)
          parsed["controls"] || parsed[:controls]
        elsif parsed.is_a?(Array)
          parsed
        else
          [parsed]
        end

        entries.each { |defn| register(defn, default_domain: domain) }
        self
      end

      def load_from_file(path, default_domain: nil)
        return self unless File.exist?(path)

        inferred_domain = default_domain || File.basename(path, ".yml")
        load_from_yaml(File.read(path), default_domain: inferred_domain)
      end

      def to_hypermedia(base_path: "/trip/prompts")
        {
          _links: {
            self: { href: base_path },
            compile: { href: "#{base_path}/compile", method: "POST" }
          },
          domains: domains,
          tags: all_tags,
          controls: @controls.transform_values(&:serialize)
        }
      end
    end
  end
end
