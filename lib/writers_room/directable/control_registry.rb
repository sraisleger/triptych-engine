module WritersRoom
	module Directable
		class ControlRegistry
			attr_reader :controls

			def initialize
				@controls = {}
			end

			def register(control_def)
				control = control_def.is_a?(Control) ? control_def : Control.new(control_def)
				@controls[control.name] = control
			end

			def get(name)
				@controls[name]
			end

			def list
				@controls.keys
			end

			def find_by_tag(tag)
				@controls.select { |_, control| control.tags.include?(tag) }
			end

			def all_tags
				@controls.values.flat_map(&:tags).uniq.sort
			end

			def load_from_file(path)
				return unless File.exist?(path)
				require "yaml"
				definitions = YAML.safe_load(File.read(path), permitted_classes: [Symbol])
				definitions = [definitions] unless definitions.is_a?(Array)
				definitions.each { |defn| register(symbolize_keys(defn)) }
				self
			end

			private

			def symbolize_keys(hash)
				hash.transform_keys { |k| k.is_a?(String) ? k.to_sym : k }.transform_values do |v|
					v.is_a?(Hash) ? symbolize_keys(v) : v
				end
			end

			def to_json(*args)
				{
					controls: @controls.transform_values(&:serialize),
					tags: all_tags
				}.to_json(*args)
			end
		end
	end
end
