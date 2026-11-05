require "securerandom"

module Subtext
	module Dimensions
		class IdentityDimension < Subtext::BaseDimension
			def initialize(profile, config = {})
				super
				@individual_id     = generate_unique_id
				@group_memberships = Set.new
				@system_registry   = {}
				@content_rating    = config[:content_rating] || :pg13
			end
			
			def register_to_system(space_name, manifest_entry)
				@system_registry[space_name] = manifest_entry
				emit_state_change!(previous: current_state, current: current_state)
			end
			
			def join_group(group_id, role = :member)
				@group_memberships << { group: group_id, role: role }
				emit_state_change!(previous: current_state, current: current_state)
			end

			attr_reader :content_rating

			def content_rating=(rating)
				previous = current_state
				@content_rating = rating
				emit_state_change!(previous: previous, current: current_state)
			end
			
			def current_state
				{
					individual_id:     @individual_id,
					group_memberships: @group_memberships.to_a,
					system_registry:   @system_registry.dup,
					content_rating:    @content_rating
				}
			end

			private

			def generate_unique_id
				SecureRandom.uuid
			end
		end
	end
end
