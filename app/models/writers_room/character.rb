module WritersRoom
  class Character < ApplicationRecord
    include LLMKit

    belongs_to :project
    has_one :profile, class_name: 'CharacterProfile', dependent: :destroy
    has_one :personality_card, through: :profile
    # `profile` is a has_one association, not a column — alias_attribute
    # raises on modern Rails. (LFB-352 repair)
    alias_method :character_profile, :profile
    has_one :subtext_state, dependent: :destroy

    # Auto-create profile after character creation
    after_create :create_default_profile
    after_create :ensure_subtext_state, if: :subtext_enabled?

    validates :name, presence: true, uniqueness: { scope: :project_id }

    # Archetype values from Dramatica
    ARCHETYPES = %w[
      protagonist antagonist guardian contagonist
      reason emotion sidekick skeptic
    ].freeze

    validates :archetype, inclusion: { in: ARCHETYPES }, allow_nil: true

    # LlmKit configuration - character-specific models
    source_models_from :openrouter

    # Default model chain for characters
    primary_llm :mythomax
    backup_llm :hermes
    fallback_llm :chimera
    default_llm :haiku

    # Rep integration — lazy-loaded to avoid Array#<< conflict
    def narrative_representation
      load_rep
      rep_class = WritersRoom::Representations::CharacterNarrativeRepresentation
      rep_class.new(self,
        character_name: name,
        archetype: archetype,
        voice_style: voice_style
      )
    end

    def with_context_modifier(modifier)
      load_rep
      @context_stack ||= Subtext::Representations::ContextStack.new
      @context_stack.push(modifier)
      self
    end

    def clear_context
      @context_stack = nil
      self
    end

    def context_modifiers
      @context_stack&.layers || []
    end

    def dramatica_archetype?
      ARCHETYPES.include?(archetype)
    end

    def llm_actor
      # Create an LLM actor instance for this character
      # This will be used by the Director to run scenes
      {
        name: name,
        personality: personality,
        system_prompt: system_prompt || default_system_prompt,
        config: llm_config
      }
    end

    def configured_model
    # Return the model configured for this character using LlmKit

    # Check if custom model is specified in llm_config
    if llm_config.present? && llm_config['model'].present?
      return llm_config['model']
    end

    # Use archetype-based model selection
    case archetype
    when 'protagonist', 'antagonist'
      # Main characters get priority models
      resolve_llm(:primary) || resolve_llm(:backup)
    when 'guardian', 'contagonist', 'reason', 'emotion'
      # Supporting characters use backup models
      resolve_llm(:backup) || resolve_llm(:fallback)
    when 'sidekick', 'skeptic'
      # Minor characters use fallback
      resolve_llm(:fallback) || resolve_llm(:default)
    else
      # Default to primary model chain
      resolve_llm(:primary) || resolve_llm(:default)
    end
  end

  def model_info
    # Get human-readable info about the model being used
    model = configured_model
    {
      model: model,
      archetype: archetype,
      priority: model_priority
    }
  end

  def default_system_prompt
    if profile && profile.personality_card
      # Use enhanced profile prompt
      base_prompt = profile.to_system_prompt
    else
      # Fallback to basic prompt
      base_prompt = "You are #{name}."
      base_prompt += " #{description}" if description.present?
      base_prompt += " You are a #{archetype} character." if archetype.present?
      base_prompt += " Speak naturally and stay in character. Keep responses conversational and concise (1-3 sentences)."
    end

    # Apply Directable controls if configured
    apply_directable_controls(base_prompt)
  end

  def apply_directable_controls(base_prompt)
    return base_prompt if directable_controls.blank? || directable_controls.empty?

    builder = WritersRoom::Directable.builder
    builder.prompt(base_prompt)

    directable_controls.each do |control_name, value|
      begin
        builder.with(control_name, value)
      rescue => e
        Rails.logger.warn("Failed to apply control #{control_name}: #{e.message}")
      end
    end

    builder.build
  end

  def apply_directable_preset(preset_name)
    preset = WritersRoom::Directable.presets[preset_name.to_sym]
    return unless preset

    self.directable_preset = preset_name
    self.directable_controls = preset.control_values
    save
  end

  def available_controls
    WritersRoom::Directable.registry.controls.values.map do |control|
      {
        name: control.name,
        description: control.description,
        type: control.type,
        scale: control.scale,
        tags: control.tags
      }
    end
  end

  def subtext_agent_id
    "character-#{id}"
  end

  def content_rating
    project&.settings&.dig('content_rating') || :pg13
  end

  def narrative_role
    archetype || 'sidekick'
  end

  def constitution_rules
    profile&.constitution || {}
  end

  def psychological_metrics
    profile&.psychological_state || {}
  end

  def scene_history
    Scene.where(project: project).order(:created_at).select do |scene|
      Array(scene.character_ids).map(&:to_i).include?(id)
    end
  end

  private

  def create_default_profile
    CharacterProfile.create!(character: self) unless profile.present?
  end

  def ensure_subtext_state
    SubtextState.find_or_create_by!(project: project, character: self, subtext_agent_id: subtext_agent_id)
  end

  def subtext_enabled?
    project&.settings&.dig('subtext_enabled') || false
  end

  def load_rep
    # Subtext::Representations is always available via writers_room require
  end

  def model_priority
    model = configured_model
    case model
    when /mythomax/ then 'primary'
    when /hermes/ then 'backup'
    when /chimera/ then 'fallback'
    when /haiku/ then 'default'
    else 'custom'
    end
  end
  end
end
