Triptych::Engine.routes.draw do
  root to: "spreads#show"
  resource :spread, only: %i[show create] do
    collection do
      post :draw
      get  :offer
    end
  end

  resources :sessions, only: %i[create show update] do
    member do
      get   :stage
      post  :beacon
      post  :splice, to: "splices#create"
      delete :splice, to: "splices#destroy"
      get   :deal, to: "deals#show"
      get   :mixer, to: "mixers#show"
      patch :mixer, to: "mixers#update"
      post  :finalize, to: "cuts#finalize"
      post  :reset
      get   :styles
      patch :switch_style
      get   :studio
    end
    resource :stream, only: [] do
      collection do
        get :playlist
        get :init
        get "seg/:sequence", to: "streams#segment", as: :segment
      end
    end
  end

  resources :cuts, only: %i[index show] do
    member do
      get :download
      get :waveform
      post :fork
      post :publish
    end
  end

  resources :auditions, only: [] do
    member do
      get :show, path: ""
    end
  end
  get "auditions/:seam_id", to: "auditions#show", as: :audition

  namespace :ops do
    resources :takes, only: %i[index show]
    resources :seams, only: %i[index show]
  end
end

