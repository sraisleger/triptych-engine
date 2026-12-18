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

      # Parallel playlist arranger — full-track multiplex playlists built
      # by drag-and-drop from the AudioProfiler-profiled candidate pool.
      get    "playlists",                to: "playlists#index",        as: :playlists
      get    "playlists/waveforms/:audio_profile_id", to: "playlists#waveform", as: :playlist_waveform
      post   "playlists/lanes",          to: "playlists#create_lane",  as: :playlist_lanes
      patch  "playlists/lanes/:id",      to: "playlists#update_lane",  as: :playlist_lane
      delete "playlists/lanes/:id",      to: "playlists#destroy_lane"
      post   "playlists/items",          to: "playlists#create_item",  as: :playlist_items
      patch  "playlists/items/:id/move", to: "playlists#move_item",    as: :move_playlist_item
      delete "playlists/items/:id",      to: "playlists#destroy_item", as: :playlist_item
      get    "almanac",                  to: "almanac#show",           as: :almanac
      post   "almanac/lane",             to: "almanac#create_lane",     as: :almanac_lane
      get    "macro",                    to: "macrocosm#show",         as: :macrocosm
      post   "macro/lane",               to: "macrocosm#create_lane",   as: :macrocosm_lane
      get    "hexagram",                 to: "hexagram#show",          as: :hexagram
      post   "hexagram/playlist",        to: "hexagram#create_playlist", as: :hexagram_playlist
      get    "tarot",                    to: "tarot#show",             as: :tarot
      post   "tarot/draw",               to: "tarot#draw",             as: :tarot_draw
      post   "tarot/playlist",           to: "tarot#create_playlist",  as: :tarot_playlist
      post   "tarot/deal",               to: "tarot#deal",             as: :tarot_deal
      get    "radio",                    to: "radio#show",             as: :radio
      get    "radio/tuning_static",      to: "radio#tuning_static",    as: :radio_tuning_static
      get    "radio/feedback",           to: "radio_feedback#index",   as: :radio_feedback
      post   "radio/feedback",           to: "radio_feedback#create"
      post   "radio/listens",            to: "radio_feedback#create_listen"
      get    "radio/breaks",             to: "radio_breaks#index",     as: :radio_breaks
      post   "radio/breaks",             to: "radio_breaks#create"
      post   "radio/breaks/generate",    to: "radio_breaks#generate"
      post   "radio/breaks/:id/voice",   to: "radio_breaks#voice",     as: :voice_radio_break
      patch  "radio/breaks/:id",         to: "radio_breaks#update",    as: :radio_break
      delete "radio/breaks/:id",         to: "radio_breaks#destroy"

      # Storyboard dream-map editor — backend-first S1 operator surface
      get   "storyboard",                    to: "storyboard#show", as: :storyboard
      get   "storyboard/:realm",             to: "storyboard#show", as: :storyboard_realm
      get   "storyboard/:realm/frames",        to: "storyboard#frames", as: :storyboard_frames, defaults: { format: :json }
      get   "storyboard/:realm/:song_key",   to: "storyboard#show", as: :storyboard_scene
      patch "storyboard/scenes/:scene_id",   to: "storyboard#update_scene", as: :storyboard_update_scene
      post  "storyboard/scenes/:scene_id/draft_structure", to: "storyboard#draft_structure", as: :storyboard_draft_structure
      post  "storyboard/frames/:frame_id/plates", to: "storyboard#upload_plate", as: :storyboard_upload_plate
      post  "storyboard/plates/:plate_id/activate", to: "storyboard#activate_plate", as: :storyboard_activate_plate
      patch "storyboard/frames/:frame_id",    to: "storyboard#update_frame", as: :storyboard_update_frame
      post  "storyboard/frames/:frame_id/split",  to: "storyboard#split_frame", as: :storyboard_split_frame
      post  "storyboard/frames/:frame_id/generate", to: "storyboard#generate_plate", as: :storyboard_generate_plate
      post  "storyboard/boards/:board_id/canary",   to: "storyboard#generate_canary", as: :storyboard_canary
      post  "storyboard/boards/:board_id/batch",    to: "storyboard#generate_batch", as: :storyboard_batch
      post  "storyboard/scenes/:scene_id/export",   to: "storyboard#export_animatic", as: :storyboard_export
      get   "storyboard/scenes/:scene_id/export_status", to: "storyboard#export_status", as: :storyboard_export_status

      # Non-destructive audio editor — cut / stitch / split via ffmpeg jobs
      get    "audio_editor",                          to: "audio_editor#index",          as: :audio_editor
      get    "audio_editor/state",                    to: "audio_editor#state"
      get    "audio_editor/library",                  to: "audio_editor#library"
      post   "audio_editor/sources",                  to: "audio_editor#create_source"
      patch  "audio_editor/sources/:id",              to: "audio_editor#update_source"
      delete "audio_editor/sources/:id",              to: "audio_editor#destroy_source"
      get    "audio_editor/sources/:id/audio",        to: "audio_editor#audio"
      post   "audio_editor/sources/:id/split",        to: "audio_editor#split_source"
      get    "audio_editor/assets",                   to: "audio_editor#assets"
      post   "audio_editor/sources/:id/send_to",      to: "audio_editor#send_to"
      post   "audio_editor/clips",                    to: "audio_editor#create_clip"
      patch  "audio_editor/clips/:id",                to: "audio_editor#update_clip"
      delete "audio_editor/clips/:id",                to: "audio_editor#destroy_clip"
      post   "audio_editor/sequences",                to: "audio_editor#create_sequence"
      patch  "audio_editor/sequences/:id",            to: "audio_editor#update_sequence"
      delete "audio_editor/sequences/:id",            to: "audio_editor#destroy_sequence"
      post   "audio_editor/renders",                  to: "audio_editor#create_render"
      get    "audio_editor/renders/:id",              to: "audio_editor#show_render"

      get "catalog", to: "catalog#index", as: :catalog
      get "readings", to: "readings#index", as: :readings
      get "lab",     to: "lab#index",     as: :lab
      get "stage",   to: "trip_stage#show", as: :trip_stage

      # Prompt Composition Studio
      get  "prompts",          to: "prompts#index",          as: :prompts
      post "prompts/compile",  to: "prompts#compile",        as: :compile_prompts
      post "prompts/presets",  to: "prompts#create_preset",  as: :prompt_presets
      post "prompts/examples", to: "prompts#record_example", as: :prompt_examples

      # Hierarchical Lyric Studio (canonical / alt / ext / draft per Work)
      resources :works, only: [] do
        resources :lyrics, controller: "lyrics", only: %i[index create]
      end

      resources :lyrics, only: %i[index show create update destroy] do
        member do
          post :promote
          post :fork_alt
          post :fork_ext
          post :analyze
          post :revise
          get  :cascade
        end
      end

      # Side-by-Side Agentic Production Co-Pilot Studio (TAP-024)
      get  "production",                     to: "production#index",          as: :production
      post "production/sessions",            to: "production#create_session", as: :production_sessions
      get  "production/:id",                 to: "production#show",           as: :production_session
      post "production/:id/sync",            to: "production#sync_reaper"
      post "production/:id/turns",           to: "production#create_turn"
      get  "production/:id/turns/:turn_id",  to: "production#show_turn"
      post "production/:id/capture_preset",  to: "production#capture_preset"
      post "production/:id/apply_preset",    to: "production#apply_preset"
      post "production/:id/scaffold",        to: "production#scaffold_take"
      post "production/:id/midi",            to: "production#generate_midi"
      post "production/:id/undo",            to: "production#undo_reaper"
      post "production/:id/distill_workflow", to: "production#distill_workflow"
      post "production/workflows/:wf_id/canary",  to: "production#run_canary"
      post "production/workflows/:wf_id/approve", to: "production#approve_canary"
      post "production/workflows/:wf_id/batch",   to: "production#run_batch"

      # Suno library: liked-song checklist dashboard + JSON query surface
      get "suno",            to: "suno#index",     as: :suno
      get "suno/playlists",  to: "suno#playlists", as: :suno_playlists
      get "suno/clips",      to: "suno#clips"
      get "suno/clips/:id",  to: "suno#clip"
      get "suno/songs",      to: "suno#songs"
      get "suno/genres",     to: "suno#genres"
      get "suno/diff",       to: "suno#diff"
      post "suno/snapshot",  to: "suno#snapshot"

      resources :albums, only: %i[index show create new edit update] do
        member do
          get :variants
          get "playlist.m3u8", action: :playlist, as: :playlist
          post :start
          patch :switch_variant
          patch :archive
        end
      end

      # Reintegrated WritersRoom narrative surfaces under /trip/narrative
      scope "/narrative", module: "writers_room", as: "narrative" do
        root to: "dashboard#index"

        resources :specs, only: %i[index new create show destroy] do
          member do
            post :chat
            post :generate
          end
        end

        resources :projects do
          member do
            get :cast
            get :board
            get :structure
            get :publications
            get :activity
          end

          resources :scenes do
            member { post :run }
            resource  :stage,   only: [:show], controller: "scene_stages"
            resource  :replay,  only: [:show], controller: "scene_replays"
            resources :reviews, only: %i[index create show], controller: "scene_reviews"
            resource  :export,  only: %i[show create], controller: "scene_exports"
          end

          resources :characters do
            resource :direction, only: %i[show update destroy], controller: "directions"
            resource :psyche,    only: [:show], controller: "psyches"
          end
        end

        resource :stage, only: [:show], controller: "stages" do
          get  "sessions/:scene_id",       action: :session, as: :session
          post "sessions/:scene_id/start", action: :start,   as: :start_session
          post "sessions/:scene_id/stop",  action: :stop,    as: :stop_session
        end
      end
    end

    initializer "triptych.migrations" do |app|
      app.config.paths["db/migrate"] << root.join("db/migrate_triptych").to_s
      # The canonical writers_room/subtext/blish chain — never deployed until
      # now because only migrate_triptych was appended (see LISTENER_FEEDBACK_PUNCHLIST).
      app.config.paths["db/migrate"] << root.join("db/migrate").to_s
    end
  end
end
