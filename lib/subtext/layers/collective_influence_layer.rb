module Subtext
  module Layers
	class CollectiveInfluenceLayer < BaseLayer
	  MAX_BLEND_FACTOR = 0.3

	  attr_reader :scope, :neighbors

	  def initialize(scope: nil, neighbors: [], **opts)
		super(**opts)
		@scope     = scope
		@neighbors = neighbors
	  end

	  protected

	  def transform(state)
		return state if @neighbors.empty?

		averages     = compute_neighbor_averages
		return state if averages.empty?

		blend_factor = [ @neighbors.size * 0.05, MAX_BLEND_FACTOR ].min
		result       = state.dup

		averages.each do |key, neighbor_avg|
		  next unless result[key].is_a?(Numeric)
		  result[key] = result[key] * (1.0 - blend_factor) + neighbor_avg * blend_factor
		end

		result[:collective_influence_factor] = blend_factor
		result[:collective_scope]            = @scope
		result
	  end

	  private

	  def compute_neighbor_averages
		buckets = Hash.new { |h, k| h[k] = [] }

		@neighbors.each do |neighbor|
		  ns = neighbor.respond_to?(:effective_state) ? neighbor.effective_state : nil
		  ns ||= neighbor.respond_to?(:profile_state) ? neighbor.profile_state : {}
		  next unless ns.is_a?(Hash)

		  ns.each do |k, v|
			buckets[k] << v if v.is_a?(Numeric)
		  end
		end

		buckets.transform_values { |vals| vals.sum.to_f / vals.size }
	  end
	end
  end
end
