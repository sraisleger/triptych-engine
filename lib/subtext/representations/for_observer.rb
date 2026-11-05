module Subtext
	module Representations
		class ForObserver
			attr_reader :source, :observer, :relationship

			def initialize(source, observer, relationship_context)
				@source = source
				@observer = observer
				@relationship = relationship_context
			end

			def visible_attributes
				base_attrs = public_attributes

				case @relationship[:type]
				when :peer       then base_attrs.merge(peer_visible_attributes)
				when :supervisor then base_attrs.merge(supervised_attributes)
				when :stranger   then base_attrs.select { |k, _v| publicly_visible?(k) }
				else base_attrs
				end
			end

			def available_interactions
				@relationship[:permissions] || default_interactions
			end

			def as_role_for_observer(role, observer)
				{
					role: role,
					observer: observer,
					capabilities: role_capabilities(role),
					relationship: @relationship
				}
			end

			private

			def public_attributes
				{
					id: @source.id,
					type: @source.class.name
				}
			end

			def peer_visible_attributes
				attrs = {}
				attrs[:context_depth] = @source.rep_context_stack.depth if @source.respond_to?(:rep_context_stack)
				attrs[:representations] = @source.representations.available_representations if @source.respond_to?(:representations)
				attrs
			end

			def supervised_attributes
				attrs = peer_visible_attributes
				attrs[:internal_state] = :visible
				attrs
			end

			def publicly_visible?(key)
				[:id, :type].include?(key)
			end

			def default_interactions
				[:observe, :query]
			end

			def role_capabilities(role)
				case role
				when :sidekick then [:assist, :follow, :support]
				when :rival    then [:compete, :challenge]
				when :mentor   then [:guide, :teach, :advise]
				else [:interact]
				end
			end
		end
	end
end
