module WritersRoom
	module CharacterProfile
		class WorkingMemoryManager
			# Redis-based working memory with four-tier architecture
			
			TIERS = {
				background: { ttl: 1.hour, capacity: 50 },   # Unconscious context
				passive: { ttl: 30.minutes, capacity: 20 },  # Available but not active
				attention: { ttl: 10.minutes, capacity: 10 }, # Conscious awareness
				focus: { ttl: 2.minutes, capacity: 3 }       # Immediate working set
			}.freeze
			
			attr_reader :profile
			
			def initialize(profile)
				@profile = profile
				@redis = redis_connection
			end
			
			# Store memory in specific tier
			def store(memory, tier: :attention)
				raise ArgumentError, "Invalid tier: #{tier}" unless TIERS.key?(tier)
				
				# Check capacity
				enforce_capacity(tier)
				
				key = tier_key(tier, memory.id)
				data = memory.to_working_memory.to_json
				
				@redis.setex(key, TIERS[tier][:ttl], data)
				
				# Track access pattern
				track_access(memory.id, tier)
			end
			
			# Retrieve from working memory (checks all tiers)
			def retrieve(memory_id)
				TIERS.keys.each do |tier|
					key = tier_key(tier, memory_id)
					data = @redis.get(key)
					return { memory: JSON.parse(data), tier: tier } if data
				end
				nil
			end
			
			# Promote memory to higher tier (more conscious)
			def promote(memory_id, from_tier:, to_tier:)
				# Validate tier progression
				tier_order = [:background, :passive, :attention, :focus]
				from_idx = tier_order.index(from_tier)
				to_idx = tier_order.index(to_tier)
				
				return unless from_idx && to_idx && to_idx > from_idx
				
				# Move data
				data = @redis.get(tier_key(from_tier, memory_id))
				return unless data
				
				@redis.del(tier_key(from_tier, memory_id))
				@redis.setex(tier_key(to_tier, memory_id), TIERS[to_tier][:ttl], data)
				
				track_access(memory_id, to_tier)
			end
			
			# Demote memory to lower tier (less conscious)
			def demote(memory_id, from_tier:, to_tier:)
				tier_order = [:background, :passive, :attention, :focus]
				from_idx = tier_order.index(from_tier)
				to_idx = tier_order.index(to_tier)
				
				return unless from_idx && to_idx && to_idx < from_idx
				
				data = @redis.get(tier_key(from_tier, memory_id))
				return unless data
				
				@redis.del(tier_key(from_tier, memory_id))
				@redis.setex(tier_key(to_tier, memory_id), TIERS[to_tier][:ttl], data)
			end
			
			# Get all memories in a tier
			def tier_contents(tier)
				pattern = "wm:#{@profile.id}:#{tier}:*"
				keys = @redis.keys(pattern)
				
				keys.map do |key|
					data = @redis.get(key)
					JSON.parse(data) if data
				end.compact
			end
			
			# Clear a tier
			def clear_tier(tier)
				pattern = "wm:#{@profile.id}:#{tier}:*"
				keys = @redis.keys(pattern)
				@redis.del(*keys) if keys.any?
			end
			
			# Clear all working memory for this profile
			def clear_all
				TIERS.keys.each { |tier| clear_tier(tier) }
			end
			
			# Get tier statistics
			def tier_stats(tier)
				contents = tier_contents(tier)
				{
					tier: tier,
					count: contents.length,
					capacity: TIERS[tier][:capacity],
					ttl: TIERS[tier][:ttl],
					utilization: (contents.length.to_f / TIERS[tier][:capacity] * 100).round(1)
				}
			end
			
			# Get all stats
			def stats
				TIERS.keys.map { |tier| tier_stats(tier) }
			end
			
			private
			
			def tier_key(tier, memory_id)
				"wm:#{@profile.id}:#{tier}:#{memory_id}"
			end
			
			def access_key(memory_id)
				"wm:access:#{@profile.id}:#{memory_id}"
			end
			
			def track_access(memory_id, tier)
				# Track access patterns for automatic promotion/demotion
				@redis.zincrby(access_key(memory_id), 1, tier.to_s)
				@redis.expire(access_key(memory_id), 1.day)
			end
			
			def enforce_capacity(tier)
				# Remove oldest items if at capacity
				contents = tier_contents(tier)
				capacity = TIERS[tier][:capacity]
				
				if contents.length >= capacity
					# Remove oldest (first in list)
					oldest_key = "wm:#{@profile.id}:#{tier}:#{contents.first['id']}"
					@redis.del(oldest_key)
				end
			end
			
			def redis_connection
				# Use Redis.current if available, otherwise create connection
				if defined?(Redis) && Redis.respond_to?(:current)
					Redis.current
				else
					# Fallback to mock for testing/development without Redis
					MockRedis.new
				end
			rescue NameError
				MockRedis.new
			end
			
			# Simple mock for development without Redis
			class MockRedis
				def initialize
					@store = {}
					@expirations = {}
				end
				
				def setex(key, ttl, value)
					@store[key] = value
					@expirations[key] = Time.current + ttl
				end
				
				def get(key)
					return nil if expired?(key)
					@store[key]
				end
				
				def del(*keys)
					keys.each { |k| @store.delete(k) }
				end
				
				def keys(pattern)
					regex = pattern_to_regex(pattern)
					@store.keys.select { |k| k.match?(regex) && !expired?(k) }
				end
				
				def zincrby(key, increment, member)
					@store[key] ||= {}
					@store[key][member] ||= 0
					@store[key][member] += increment
				end
				
				def expire(key, seconds)
					@expirations[key] = Time.current + seconds
				end
				
				private
				
				def expired?(key)
					return false unless @expirations[key]
					Time.current > @expirations[key]
				end
				
				def pattern_to_regex(pattern)
					Regexp.new("^#{Regexp.escape(pattern).gsub('\*', '.*')}$")
				end
			end
		end
	end
end
