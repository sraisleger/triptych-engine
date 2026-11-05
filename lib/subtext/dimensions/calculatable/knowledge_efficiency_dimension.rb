module Subtext
  module Dimensions
	class KnowledgeEfficiencyDimension < Subtext::Dimensions::CalculatableDimension
	  def initialize(profile, config = {})
		super(profile, {
		  algorithm:  config[:algorithm] || ->(state) { 
			{
			   efficiency_score: efficiency_score,
			   knowledge_gap: knowledge_gap,
			   surplus_penalty: calculate_surplus_penalty
			}
		  },
		  depends_on: [ :roles, :environmental ],
		  frequency:  :always
		})

		@required_knowledge    = config[:requirements] || {}
		@current_knowledge     = {}
		@acquisition_rate      = 0
		@processing_efficiency = 1.0
	  end

	  def learn(domain, amount)
		@current_knowledge[domain] ||= 0
		@current_knowledge[domain] += amount
		recalculate! if respond_to?(:recalculate!)
	  end

	  def knowledge_gap
		@required_knowledge.to_h do |domain, level|
		  current = @current_knowledge[domain] || 0
		  [ domain, [ level - current, 0 ].max ]
		end
	  end

	  def efficiency_score
		total_gap = knowledge_gap.values.sum

		# Efficiency improves as gap closes, but surplus can create different inefficiencies
		base_efficiency = 1.0 / (1.0 + total_gap)
		surplus_penalty = calculate_surplus_penalty

		base_efficiency * (1.0 - surplus_penalty)
	  end

	  private

	  def calculate_surplus_penalty
		surplus = @required_knowledge.map do |domain, level|
		  current = @current_knowledge[domain] || 0
		  [ 0, current - level ].max
		end.sum
		
		# Small penalty (max 0.2) for having too much irrelevant/distracting knowledge
		[surplus * 0.05, 0.2].min
	  end
	end
  end
end
