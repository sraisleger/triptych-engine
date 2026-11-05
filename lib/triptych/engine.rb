require "rails"
require_relative "config"
require_relative "ffmpeg_helper"
require_relative "../subtext"

module Triptych
  class Engine < ::Rails::Engine
    isolate_namespace Triptych

    # Prevent Rails autoloader from managing Subtext/Backbeat/Blish directories.
    initializer "triptych.autoload_ignore", before: :set_autoload_paths do
      next unless Rails.respond_to?(:autoloaders) && Rails.autoloaders.respond_to?(:main)
      Rails.autoloaders.main.ignore(root.join("lib/subtext").to_s)
      Rails.autoloaders.main.ignore(root.join("lib/subtext.rb").to_s)
      Rails.autoloaders.main.ignore(root.join("lib/backbeat").to_s)
      Rails.autoloaders.main.ignore(root.join("lib/backbeat.rb").to_s)
      Rails.autoloaders.main.ignore(root.join("lib/blish").to_s)
      Rails.autoloaders.main.ignore(root.join("lib/blish.rb").to_s)
    end

    # Load Backbeat after all engines are initialized.
    config.after_initialize do
      require_relative "../backbeat"
    end

    initializer "triptych.blish" do
      Blish.register_source(:triptych,
        type: :engine,
        display_name: "Triptych",
        capabilities: [:create_book, :update_book, :create_leaf, :update_leaf, :read, :search],
        default_namespace: "triptych"
      )
    end

    config.generators do |g|
      g.test_framework :rspec
    end

    initializer "triptych.assets" do |app|
      if app.config.respond_to?(:assets)
        app.config.assets.paths << root.join("app/assets/stylesheets")
        app.config.assets.paths << root.join("app/assets/images")
        app.config.assets.paths << root.join("app/javascript")
      end
    end

    initializer "triptych.importmap", before: "importmap" do |app|
      if app.config.respond_to?(:importmap)
        app.config.importmap.paths << root.join("config/importmap.rb")
        app.config.importmap.cache_sweepers << root.join("app/javascript")
      end
    end

    config.paths["config/routes.rb"] = []

    routes do
      root to: "spreads#show"
      resource :spread, only: %i[show create] do
        collection do
          post :draw
          get  :offer
        end
      end

      namespace :ops do
        resources :takes, only: %i[index show]
        resources :seams, only: %i[index show]
      end

      resources :sessions, only: %i[create show update] do
        member do
          get "stage",                  to: "sessions#stage",   as: :stage
          get "stream/playlist.m3u8", to: "streams#playlist", as: :playlist
          get "stream/init.mp4",      to: "streams#init",     as: :init
          get "stream/seg/:sequence", to: "streams#segment",  as: :segment
          post "splice",               to: "splices#create",   as: :splice
          delete "splice",             to: "splices#destroy",  as: :cancel_splice
          post "finalize",             to: "cuts#finalize",    as: :finalize
          post "reset",                to: "sessions#reset",   as: :reset
          get "deal",                  to: "deals#show",       as: :deal
          post "beacon",               to: "beacons#create",   as: :beacon
          get "mixer",                 to: "mixers#show",      as: :mixer
          patch "mixer",               to: "mixers#update",    as: :update_mixer
          get "styles",                to: "sessions#styles",  as: :styles
          patch "switch_style",        to: "sessions#switch_style", as: :switch_style
          get "studio",                to: "sessions#studio",  as: :studio
          post "from_wall",             to: "sessions#from_wall", as: :from_wall
        end
      end

      resources :cuts, only: %i[index show] do
        member do
          get "download",               to: "cuts#download",    as: :download
          get "waveform",               to: "cuts#waveform",    as: :waveform
          post "fork",                  to: "cuts#fork",        as: :fork
          post "publish",               to: "cuts#publish",     as: :publish
        end
      end

      get "auditions/:seam_id", to: "auditions#show", as: :audition

      get "catalog", to: "catalog#index", as: :catalog
      get "readings", to: "readings#index", as: :readings

      resources :albums, only: %i[index show create new edit update] do
        member do
          get :variants
          get "playlist.m3u8", action: :playlist, as: :playlist
          post :start
          patch :switch_variant
          patch :archive
        end
      end
    end

    initializer "triptych.migrations" do |app|
      app.config.paths["db/migrate"] << root.join("db/migrate_triptych").to_s
    end
  end
end
