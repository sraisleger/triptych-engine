require_relative "../test_helper"
require_relative "../../lib/subtext/base_dimension"
require_relative "../../lib/subtext/dimensions/calculatable_dimension"
require_relative "../../lib/subtext/dimensions/calculatable/knowledge_efficiency_dimension"

class KnowledgeEfficiencyDimensionTest < Minitest::Test
  class FakeProfile
    def object
      OpenStruct.new(id: "agent_123")
    end

    def state
      @state ||= {}
    end

    def invalidate_cache!(*args)
    end
  end

  def setup
    @profile = FakeProfile.new
    # Setup some base config without full calculatable hook mechanics to keep test simple
    @dimension = Subtext::Dimensions::KnowledgeEfficiencyDimension.new(@profile, {
      requirements: { ruby: 5, elixr: 3 }
    })
  end

  def test_initial_gap_calculates_correctly
    gap = @dimension.knowledge_gap
    assert_equal 5, gap[:ruby]
    assert_equal 3, gap[:elixr]
    assert_equal 8, gap.values.sum
  end

  def test_learn_decreases_gap
    @dimension.learn(:ruby, 2)
    gap = @dimension.knowledge_gap
    assert_equal 3, gap[:ruby]
    assert_equal 6, gap.values.sum

    # Over-learning (surplus)
    @dimension.learn(:ruby, 5)
    gap = @dimension.knowledge_gap
    assert_equal 0, gap[:ruby] # Gap shouldn't be negative
  end

  def test_efficiency_score_improves_as_gap_shrinks
    initial_score = @dimension.efficiency_score
    
    @dimension.learn(:ruby, 5)
    @dimension.learn(:elixr, 3)
    
    final_score = @dimension.efficiency_score
    
    assert final_score > initial_score
    assert_equal 1.0, final_score # 100% efficient when gap is 0
  end

  def test_surplus_creates_penalty
    @dimension.learn(:ruby, 10) # Required 5, Surplus 5
    @dimension.learn(:elixr, 3)
    
    final_score = @dimension.efficiency_score
    
    # Due to surplus, efficiency should be penalized slightly from 1.0
    assert final_score < 1.0
    # Formula: max penalty is 0.2
    assert_in_delta 0.8, final_score, 0.05
  end

  def test_algorithm_proc_returns_useful_metrics
    # If standard current_state isn't directly wired in test, we can call the alg proc
    alg = @dimension.config[:algorithm]
    metrics = alg.call({})

    assert metrics.key?(:efficiency_score)
    assert metrics.key?(:knowledge_gap)
  end
end
