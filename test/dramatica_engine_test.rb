require "test_helper"
require_relative "../lib/writers_room/engines/dramatica"

class DramaticaEngineTest < Minitest::Test
  def setup
    @engine = WritersRoom::Engines::Dramatica.create_engine
  end

  def test_engine_creation
    assert_instance_of WritersRoom::Engines::Dramatica::DramaticaEngine, @engine
  end

  def test_random_generation
    result = @engine.generate(mode: :random)
    assert result[:storyform]
    assert_instance_of WritersRoom::Engines::Dramatica::Core::Storyform, result[:storyform]
    assert result[:summary]
  end

  def test_expert_mode_generation
    dynamics = {
      resolve: :steadfast, growth: :stop, approach: :doing,
      mental_sex: :male, driver: :action, limit: :optionlock,
      outcome: :failure, judgment: :bad,
      overall_story_domain: :physics, main_character_domain: :mind,
      impact_character_domain: :psychology, relationship_domain: :universe
    }
    storyform = @engine.generate(mode: :expert, dynamics: dynamics)[:storyform]
    assert_equal :steadfast, storyform.dynamics.resolve
    assert_equal :failure, storyform.dynamics.outcome
    assert_equal :bad, storyform.dynamics.judgment
    assert_equal :tragedy, storyform.story_type
  end

  def test_story_types
    triumph = @engine.generate(mode: :expert, dynamics: { outcome: :success, judgment: :good })
    assert_equal :triumph, triumph[:storyform].story_type

    tragedy = @engine.generate(mode: :expert, dynamics: { outcome: :failure, judgment: :bad })
    assert_equal :tragedy, tragedy[:storyform].story_type
  end

  def test_throughlines
    storyform = @engine.generate(mode: :random)[:storyform]
    assert storyform.overall_story
    assert storyform.main_character
    assert storyform.impact_character
    assert storyform.relationship
    assert_equal :overall, storyform.overall_story.type
    assert_equal :main, storyform.main_character.type
    assert_equal :impact, storyform.impact_character.type
    assert_equal :relationship, storyform.relationship.type
  end

  def test_characters
    storyform = @engine.generate(mode: :random)[:storyform]
    assert storyform.objective_characters.size >= 2
    assert storyform.protagonist
    assert storyform.antagonist
  end

  def test_illustration
    storyform = @engine.generate(mode: :random)[:storyform]
    illustrated = @engine.illustrate(storyform, genre: 'noir', setting: '1940s', tone: 'dark')
    assert illustrated[:characters]
    assert illustrated[:scenes]
    assert illustrated[:thematic_statement]
  end

  def test_tarot_translation
    result = @engine.translate(:tarot, :dramatica, :cups)
    assert_equal :mind, result[:translated]
    assert_equal 1.0, result[:confidence]
  end

  def test_i_ching_consultation
    storyform = @engine.generate(mode: :random)[:storyform]
    result = @engine.apply_i_ching(storyform, "What happens next?")
    assert result[:hexagram]
    assert result[:hexagram_name]
    assert result[:narrative_interpretation]
  end

  def test_element_registry
    registry = @engine.generator.element_registry
    assert registry.all_elements.size > 0
    assert registry.elements_for_domain(:physics).size > 0
    assert registry.random_element
  end

  def test_archetype_templates
    protagonist = WritersRoom::Engines::Dramatica::Characters::ArchetypeTemplates
      .create_archetypal_character(:protagonist, name: 'Hero')
    assert_equal 'Hero', protagonist.name
    assert_equal :protagonist, protagonist.archetype
    assert protagonist.motivations.include?(:pursuit)
    assert protagonist.motivations.include?(:consider)
  end

  def test_domain_structure
    domains = WritersRoom::Engines::Dramatica::Core::DomainStructure.domain_names
    assert_equal 4, domains.size
    assert_includes domains, :universe
    assert_includes domains, :physics
    assert_includes domains, :mind
    assert_includes domains, :psychology
  end

  def test_story_dynamics_validation
    assert_raises(ArgumentError) do
      WritersRoom::Engines::Dramatica::Core::StoryDynamics.new(resolve: :invalid_option)
    end
  end
end
