require "rails"

module WritersRoom
	class Engine < ::Rails::Engine
		isolate_namespace WritersRoom

		config.generators do |g|
			g.test_framework :test_unit
		end

		initializer "writers_room.assets" do |app|
			if app.config.respond_to?(:assets)
				app.config.assets.paths << root.join("app/assets/stylesheets")
				app.config.assets.paths << root.join("app/assets/javascripts")
			end
		end

		initializer "writers_room.importmap", before: "importmap" do |app|
			app.config.importmap.paths << root.join("config/importmap.rb") if app.config.respond_to?(:importmap)
		end

		initializer "writers_room.blish" do
			Blish.register_source(:writers_room,
				type: :engine,
				display_name: "WritersRoom",
				capabilities: [:create_book, :update_book, :create_leaf, :update_leaf, :append_entry, :read, :search],
				default_namespace: "writers_room"
			)
		end

		initializer "writers_room.subtext", after: :load_config_initializers do
			next unless defined?(Subtext)
			begin
				Subtext.boot!
				Rails.logger.info("Subtext behavioral runtime booted for WritersRoom")
			rescue => e
				Rails.logger.warn("Subtext boot failed: #{e.message}")
			end
		end
	end
end
