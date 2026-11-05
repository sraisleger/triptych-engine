module WritersRoom
  class SubtextBehaviorEngine
    class BehaviorStackManager
      PHASE_PATHS = {
        opening:         'writers_room.scene.opening',
        rising_action:   'writers_room.scene.rising_action',
        midpoint:        'writers_room.scene.midpoint',
        climax:          'writers_room.scene.climax',
        falling_action:  'writers_room.scene.falling_action',
        resolution:      'writers_room.scene.resolution'
      }.freeze

      ARCHETYPE_SHORT_NAMES = {
        'protagonist' => 'prot', 'antagonist' => 'antag',
        'guardian' => 'guard', 'contagonist' => 'contag',
        'reason' => 'reason', 'emotion' => 'emotion',
        'sidekick' => 'side', 'skeptic' => 'skeptic'
      }.freeze

      attr_reader :stacks, :i18n_loaded

      def initialize
        @stacks = {}
        @i18n_loaded = false
      end

      def load_i18n!(base_path: nil)
        return if @i18n_loaded
        require 'i18n'
        yaml_path = File.expand_path('config/locales/writers_room.en.yml',
          base_path || File.expand_path('../../../..', __dir__))
        I18n.load_path << yaml_path unless I18n.load_path.include?(yaml_path)
        I18n.reload!
        begin
          Subtext::I18n::LocationLoader.load!(
            router: Subtext::Routing::StackRegistry,
            base_path: base_path || File.expand_path('../../../..', __dir__),
            load_path_globs: ['config/locales/writers_room.*.yml'],
            reload: true,
            strict: false)
        rescue => e
          Rails.logger.warn("[SubtextBehaviorEngine] LocationLoader: #{e.message}")
        end
        @i18n_loaded = true
        build_stacks!
      end

      def get_stack(phase, archetype)
        key = "#{phase}:#{archetype}"
        @stacks[key] || build_stack(phase, archetype)
      end

      def apply_to_agent(subtext_agent, phase, archetype, extra_state = {})
        stack = get_stack(phase, archetype)
        return extra_state unless stack && !stack.empty?
        base_state = subtext_agent.profile_state.merge(extra_state)
        base_state[:agent] = subtext_agent
        base_state[:phase] = phase
        base_state[:archetype] = archetype
        stack.call(base_state)
      end

      def phase_instructions(archetype, phase)
        return nil unless @i18n_loaded
        short = ARCHETYPE_SHORT_NAMES[archetype.to_s] || archetype.to_s
        path = PHASE_PATHS[phase]
        I18n.t("#{path}.roles.#{short}.instructions", default: nil)
      end

      private

      def build_stacks!
        PHASE_PATHS.each_key do |phase|
          ARCHETYPE_SHORT_NAMES.values.each do |arch|
            stack = build_stack(phase, arch)
            @stacks["#{phase}:#{arch}"] = stack if stack
          end
        end
      end

      def build_stack(phase, archetype)
        stack = Subtext::Layers::BehaviorStack.new("wr_#{phase}_#{archetype}")
        layers_for_phase(phase).each do |entry|
          type = entry[:type]
          opts = entry.reject { |k, _| k == :type }
          layer = build_layer(type, **opts)
          stack.add_layer(layer) if layer
        end
        stack
      end

      def layers_for_phase(phase)
        case phase.to_sym
        when :opening
          [{ type: :role_overlay }, { type: :focus, amplification: 0.5 }, { type: :environmental }]
        when :rising_action
          [{ type: :role_overlay }, { type: :creativity, amplification: 0.4 }, { type: :environmental }]
        when :midpoint
          [{ type: :role_overlay }, { type: :focus, amplification: 0.6 }, { type: :adaptive }]
        when :climax
          [{ type: :role_overlay }, { type: :focus, amplification: 0.9 }, { type: :constraint_relax }]
        when :falling_action
          [{ type: :role_overlay }, { type: :creativity, amplification: 0.3 }, { type: :adaptive }]
        when :resolution
          [{ type: :role_overlay }, { type: :focus, amplification: 0.4 }]
        else
          []
        end
      end

      def build_layer(type, **opts)
        return nil unless defined?(Subtext::Layers)
        case type
        when :role_overlay then Subtext::Layers::RoleOverlayLayer.new(**opts)
        when :focus then Subtext::Layers::FocusAmplifierLayer.new(**opts)
        when :creativity then Subtext::Layers::CreativityAmplifierLayer.new(**opts)
        when :environmental then Subtext::Layers::EnvironmentalPressureLayer.new(**opts)
        when :adaptive then Subtext::Layers::AdaptivePressureLayer.new(**opts)
        when :constraint_relax then Subtext::Layers::ConstraintRelaxationLayer.new(**opts)
        end
      rescue => e
        Rails.logger.warn("[BehaviorStackManager] Layer build failed: #{e.message}")
        nil
      end
    end
  end
end
