Rails.application.routes.draw do
  # Les comptes (30 octobre) : l'inscription transforme le visiteur en compte, la connexion rattache ce qui a été fait sans compte
  devise_for :users, controllers: { registrations: "users/registrations", sessions: "users/sessions" }
  devise_scope :user do
    get "inscription", to: "users/registrations#new", as: :inscription
    get "connexion", to: "users/sessions#new", as: :connexion
  end
  root to: "objectives#home"
  # Accueil (US26) : saisie, recherche et accès à Mes objectifs, depuis le mot SnailR sur chaque écran
  get "accueil", to: "objectives#new", as: :accueil
  # L'entrée (29 octobre) : la promesse, puis l'âge, avant la première saisie
  get "bienvenue", to: "bienvenue#show", as: :bienvenue
  post "bienvenue", to: "bienvenue#create"
  get "recherche", to: "recherches#index", as: :recherche
  # Explorer (US15) : objectifs recommandés par l'app et partagés par d'autres
  get "explorer", to: "explorer#show", as: :explorer
  # Réalisations (US25) : tout ce qui est fait
  get "realisations", to: "realisations#show", as: :realisations
  get "compte", to: "accounts#show", as: :compte
  # Points (29 octobre) : le barème des étapes, et les étapes de la personne avec leurs points
  get "points", to: "points#show", as: :points
  # Marques partenaires exemple (29 octobre) : la marque, sa promotion ou son cadeau, les points requis
  get "partenaires", to: "partenaires#index", as: :partenaires
  get "partenaires/:slug", to: "partenaires#show", as: :partenaire
  patch "compte", to: "accounts#update"

  # Relance (US07) : réglage, désinscription, et liens en un geste des e-mails
  get "relance", to: "relances#show", as: :relance
  patch "relance", to: "relances#update"
  delete "relance", to: "relances#destroy"
  get "r/:token/:action_name", to: "relance_links#open", as: :relance_link

  # Lien magique (US09) : laisser son e-mail après la première étape, ou redemander son lien
  post "lien", to: "magic_links#create", as: :magic_link
  post "lien/retrouver", to: "magic_links#request_link", as: :request_magic_link
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # PWA : manifeste et service worker, l'application s'installe depuis le navigateur
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  resources :objectives, only: [:new, :create, :index, :show, :destroy] do
    # L'ordre de Mes défis, par appui long et glisser (29 octobre)
    collection { patch :ordonner }
    member do
      patch :toggle_share
      # La petite croix du soutien d'une marque, au-dessus de la spirale (30 octobre)
      patch :fermer_soutien
      # Ordre des étapes (US23)
      get :ordre, to: "orders#show"
      patch :ordre, to: "orders#update"
    end
  end

  resources :events, only: [:create]

  # Les propositions de défis et leurs votes sont retirés (30 octobre) ; les données déjà saisies restent en base

  resources :steps, only: [:show] do
    member do
      patch :mark_step_as_done
      post :shrink
      post :postpone
      post :intention
      post :split
      post :reponse, action: :answer
      post :fiche
      post :ressources
    end
  end
end
