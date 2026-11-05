WritersRoom::Engine.routes.draw do
	root to: "dashboard#index"

	# ── Development: spec intake & consultation ──
	resources :specs, only: [:index, :new, :create, :show, :destroy] do
		member do
			post :chat
			post :generate
		end
	end

	# ── Productions ──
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
			resource  :stage,  only: [:show], controller: "scene_stages"
			resource  :replay, only: [:show], controller: "scene_replays"
			resources :reviews, only: [:index, :create, :show], controller: "scene_reviews"
			resource  :export, only: [:show, :create], controller: "scene_exports"
		end

		resources :characters do
			resource :direction, only: [:show, :update, :destroy], controller: "directions"
			resource :psyche,    only: [:show], controller: "psyches"
		end
	end

	# ── Stage: global control room ──
	resource :stage, only: [:show], controller: "stages" do
		get  "sessions/:scene_id", action: :session, as: :session
		post "sessions/:scene_id/start", action: :start
		post "sessions/:scene_id/stop",  action: :stop
	end

	# ── Drama: Dramatica reference & storyform tooling (feature-flaggable) ──
	namespace :drama do
		root to: "storyforms#index"

		resources :storyforms do
			member do
				get :summary
				post :generate
				post :illustrate
			end

			collection do
				get :wizard
				post :create_from_wizard
			end
		end

		resources :elements, only: [:index, :show]
		resources :characters, only: [:index, :show, :new, :create]

		namespace :integration do
			post :tarot
			post :i_ching
			post :translate
		end
	end
end
