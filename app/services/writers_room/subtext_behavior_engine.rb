module WritersRoom
  class SubtextBehaviorEngine
    attr_reader :workspace, :interaction_hierarchy, :stack_manager,
                :prompt_enhancer, :dialog_engine, :event_trigger,
                :memory_bridge, :agents, :project

    def initialize(project)
      @project = project
      raise "Subtext not loaded" unless defined?(Subtext)
      @workspace = Subtext::Workspace.new(project.subtext_workspace_name)
      @interaction_hierarchy = InteractionHierarchy.new(@workspace)
      @stack_manager = BehaviorStackManager.new
      @prompt_enhancer = PromptEnhancer.new(@stack_manager)
      @dialog_engine = DialogTurnEngine.new(self)
      @event_trigger = NarrativeEventTrigger.new(self)
      @memory_bridge = MemoryBridge.new(self)
      @agents = {}
      @event_cursors = {}
      @active = false
    end

    def active? = @active

    def activate!(load_i18n: true)
      return if @active
      @stack_manager.load_i18n! if load_i18n
      restore_agents!
      @active = true
      self
    end

    def register_character(character)
      agent = Subtext::Agent.new(
        id: character.subtext_agent_id, name: character.name, workspace: @workspace)
      seed_dimensions(agent, character)
      @workspace.register_agent(agent)
      @agents[character.subtext_agent_id] = agent
      ds = character.subtext_state
      agent.effective_state = ds.effective_state if ds&.effective_state.present?
      agent
    end

    def get_agent(id); @agents[id]; end

    def get_or_create_agent(character)
      @agents[character.subtext_agent_id] || register_character(character)
    end

    def start_scene!(scene)
      participants = scene.characters.map { |c| get_or_create_agent(c) }
      @interaction_hierarchy.start_scene!(scene.id, participants, Scene::SCENE_PHASES)
      @interaction_hierarchy.advance_to_phase!(scene.id, scene.current_phase)
    end

    def advance_phase!(scene)
      @interaction_hierarchy.advance_to_phase!(scene.id, scene.current_phase)
    end

    def end_scene!(scene)
      @interaction_hierarchy.end_scene!(scene.id)
      @memory_bridge.sync_scene!(scene)
      persist_state!
    end

    def enhance_prompt(character, base_prompt, scene_state)
      return base_prompt unless @active
      agent = get_agent(character.subtext_agent_id)
      return base_prompt unless agent
      @prompt_enhancer.enhance(character, agent, base_prompt, scene_state)
    end

    def select_speaker(characters, scene_state)
      return characters.first unless @active
      @dialog_engine.select_speaker(characters, scene_state)
    end

    def check_narrative_events(character, dialog, scene_state)
      return [] unless @active
      @event_trigger.check(character, dialog, scene_state)
    end

    def update_state_from_dialog!(character, dialog_line, scene_state)
      return unless @active
      agent = get_agent(character.subtext_agent_id)
      return unless agent
      @event_trigger.apply_dialog_effects(agent, dialog_line, scene_state)
      agent.recalculate_effective_state!
    end

    def apply_collective_effects!(scene)
      return unless @active
      participants = scene.characters.map { |c| get_agent(c.subtext_agent_id) }.compact
      return if participants.size < 2
      region = "scene-#{scene.id}"
      vector = compute_collective_vector(participants)
      participants.each { |a| a.apply_collective_influence(region: region, vector: vector) }
    end

    def scene_should_end?(scene, turn)
      return false unless @active
      participants = scene.characters.map { |c| get_agent(c.subtext_agent_id) }.compact
      return false if participants.empty?
      avg_exhaustion = participants.map { |a| a.effective_state&.dig(:exhaustion) || 5.0 }.sum / participants.size
      avg_anxiety = participants.map { |a| a.effective_state&.dig(:anxiety) || 5.0 }.sum / participants.size
      return true if avg_exhaustion > 8.5
      return true if scene.current_phase == 'resolution' && avg_anxiety > 9.0
      false
    end

    def persist_state!
      @agents.each do |agent_id, agent|
        character = project.characters.find { |c| c.subtext_agent_id == agent_id }
        next unless character
        ds = character.subtext_state || SubtextState.create!(
          project: project, character: character, subtext_agent_id: agent_id)
        ds.update!(
          dimension_state: agent.profile_state,
          effective_state: agent.effective_state || {},
          event_stream_cursor: @event_cursors[agent_id] || {})
      end
    end

    def event_cursor_for(agent_id); @event_cursors[agent_id] || {}; end
    def tick!; @workspace.tick!; end

    private

    def restore_agents!
      project.characters.each { |c| register_character(c) }
    end

    def seed_dimensions(agent, character)
      profile = agent.profile
      seed_pref_dimension(profile, character)
      seed_identity_dimension(profile, character)
      seed_roles_dimension(profile, character)
      seed_cuffs_dimension(profile, character)
      seed_interaction_aware_dimension(profile, character)
      seed_loc_dimension(profile, character)
    end

    def seed_pref_dimension(profile, character)
      dim = Subtext::Dimensions::PrefDimension.new(profile, {})
      metrics = character.psychological_metrics
      %w[cynicism hope trust confidence anxiety exhaustion emotional_openness].each do |m|
        dim.set_preference(m.to_sym, (metrics[m] || 5.0).to_f)
      end
      dim.set_preference(:archetype, character.narrative_role.to_sym)
      dim.set_preference(:arc_type, (character.profile&.arc_type || :stasis).to_sym)
      profile.add_dimension(:pref, dim)
    end

    def seed_identity_dimension(profile, character)
      dim = Subtext::Dimensions::IdentityDimension.new(profile, {})
      dim.join_group(:writers_room)
      dim.register_to_system(:character, character.subtext_agent_id)
      dim.content_rating = character.content_rating if dim.respond_to?(:content_rating=)
      profile.add_dimension(:identity, dim)
    end

    def seed_roles_dimension(profile, character)
      dim = Subtext::Dimensions::RolesDimension.new(profile, {})
      profile.add_dimension(:roles, dim)
    end

    def seed_cuffs_dimension(profile, character)
      rules = character.profile&.cuff_rules || []
      dim = Subtext::Dimensions::CuffsDimension.new(profile, { rule_set: rules })
      profile.add_dimension(:cuffs, dim)
    end

    def seed_interaction_aware_dimension(profile, character)
      dim = Subtext::Dimensions::InteractionAwareDimension.new(profile, {})
      profile.add_dimension(:interaction_aware, dim)
    end

    def seed_loc_dimension(profile, character)
      dim = Subtext::Dimensions::LocDimension.new(profile, {})
      dim.enter_space(:narrative_space)
      profile.add_dimension(:loc, dim)
    end

    def compute_collective_vector(agents)
      states = agents.map(&:effective_state).compact
      return {} if states.empty?
      keys = states.flat_map(&:keys).uniq
      keys.each_with_object({}) do |key, vec|
        values = states.filter_map { |s| s[key] }.grep(Numeric)
        vec[key] = values.sum.to_f / values.size unless values.empty?
      end
    end
  end
end
