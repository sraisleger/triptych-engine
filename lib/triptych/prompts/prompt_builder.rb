# frozen_string_literal: true

module Triptych
  module Prompts
    # Composes a base prompt (with optional `{{slot}}` interpolation), active
    # `PromptControls` fragments, presets, and `SkillMemory` keeper examples.
    class PromptBuilder
      attr_reader :registry, :base_prompt, :slot_values, :active_controls, :skill_memory_controls

      def initialize(registry = Prompts.registry)
        @registry = registry
        @base_prompt = ""
        @slot_values = {}
        @active_controls = {}
        @skill_memory_controls = []
      end

      def prompt(text)
        @base_prompt = text.to_s
        self
      end

      def template(template_record)
        @base_prompt = template_record.content.to_s
        with_controls(template_record.active_controls || {})
        self
      end

      def slot(key, value)
        @slot_values[key.to_s] = value
        self
      end

      def slots(hash)
        (hash || {}).each { |k, v| slot(k, v) }
        self
      end

      def with(control_name, value)
        control = @registry.get(control_name)
        raise ArgumentError, "Unknown control: #{control_name}" unless control

        @active_controls[control.name] = { control: control, value: value }
        self
      end

      def with_controls(hash)
        (hash || {}).each do |name, val|
          next if val.nil? || val.to_s.empty?
          next unless @registry.get(name)

          with(name, val)
        end
        self
      end

      def with_preset(preset)
        if preset.respond_to?(:apply_to)
          preset.apply_to(self)
        elsif preset.is_a?(Hash)
          with_controls(preset)
        end
        self
      end

      def with_skill_memory(*control_names)
        names = control_names.flatten.map(&:to_s)
        names = @active_controls.keys if names.empty?
        @skill_memory_controls = (@skill_memory_controls + names).uniq
        self
      end

      def interpolated_prompt
        return @base_prompt if @slot_values.empty?

        @base_prompt.gsub(/\{\{\s*([a-zA-Z0-9_]+)\s*\}\}/) do |match|
          key = Regexp.last_match(1)
          @slot_values.key?(key) ? @slot_values[key].to_s : match
        end
      end

      def unresolved_slots
        interpolated_prompt.scan(/\{\{\s*([a-zA-Z0-9_]+)\s*\}\}/).flatten.uniq
      end

      def build
        rendered_base = interpolated_prompt
        return rendered_base if @active_controls.empty? && @skill_memory_controls.empty?

        sections = []
        sections << rendered_base unless rendered_base.empty?

        if @active_controls.any?
          fragments = @active_controls.values.map { |e| e[:control].to_prompt_fragment(e[:value]) }
          sections << "--- ACTIVE PROMPT CONTROLS ---\n#{fragments.join("\n\n")}\n--- END PROMPT CONTROLS ---"
        end

        if @skill_memory_controls.any?
          mem_fragments = @skill_memory_controls.filter_map do |cname|
            val = @active_controls.dig(cname, :value)
            @registry.skill_memory.to_skill_fragment(cname, near_value: val)
          end
          sections << mem_fragments.join("\n\n") if mem_fragments.any?
        end

        sections << "Modulate style, structure, and choices strictly according to all active prompt controls."
        sections.join("\n\n")
      end

      def to_h
        {
          base_prompt: @base_prompt,
          interpolated_prompt: interpolated_prompt,
          unresolved_slots: unresolved_slots,
          slots: @slot_values,
          controls: @active_controls.transform_values do |e|
            {
              control: e[:control].name,
              value: e[:value],
              type: e[:control].type,
              domain: e[:control].domain,
              description: e[:control].description
            }
          end,
          compiled_prompt: build
        }
      end
    end
  end
end
