# frozen_string_literal: true

Rails.application.routes.draw do
  mount LetterOpenerWeb::Engine, at: '/letter_opener' if Rails.env.development?

  resource :locale, only: :update

  resources :join, param: :code, only: %i[show new] do
    collection do
      post :create
      get :lookup
      get :done
    end
  end
  resources :story_groups do
    get :confirm_destroy, on: :member
    get :preset_preview, on: :collection
    post :csv_preset_preview, on: :collection
    get :created, on: :member

    resource :ranking, only: %i[show update], controller: :ranking do
      get :confirm_visibility
      get :confirm_mode
    end

    resources :items, except: :show do
      get :confirm_destroy, on: :member

      collection do
        get :new_import
        post :import
        post :confirm_import
      end
    end

    resources :activity_group_templates, except: %i[index show] do
      get :confirm_destroy, on: :member

      collection do
        get :new_import
        post :import
        post :confirm_import
      end
    end
    resources :group_materials, only: %i[index new create destroy] do
      get :confirm_destroy, on: :member
      resource :download, only: :show, controller: 'group_material_downloads'
    end
    resources :activity_groups, except: :show do
      get :confirm_destroy, on: :member
      resource :students_activity_group_categories, only: %i[edit update]
    end
    resources :ranks, except: :show do
      get :confirm_destroy, on: :member

      collection do
        get :new_import
        post :import
        post :confirm_import
      end
    end
    resources :badges, except: :show do
      get :confirm_destroy, on: :member

      collection do
        get :new_import
        post :import
        post :confirm_import
      end
    end
    resources :teachers, only: %i[new index create destroy] do
      get :confirm_destroy, on: :member
      post :invite, on: :collection
    end
    resources :teacher_invitations, only: :destroy
    resources :students, except: %i[new create] do
      member do
        post :update_lives
        get :confirm_destroy
      end

      collection do
        get :new_import
        post :import
      end

      resource :currency_adjustment, only: %i[new create]
      resources :students_badges, path: :badges, as: :badges, only: %i[new create destroy] do
        get :confirm_destroy, on: :member
      end

      resources :currency_transactions, only: :index
      resources :students_items, path: :items, only: %i[index]
    end

    resources :shop, only: :index do
      member do
        get :confirm_buy
        post :buy
      end
    end

    resource :membership, only: %i[edit update destroy], controller: :story_group_memberships do
      get :confirm_leave
      get :nickname
    end

    resource :export, only: %i[show], controller: :story_group_exports do
      get :download
    end

    resources :story_group_invites, path: :invites, as: :invites do
      get :confirm_destroy, on: :member
      get :quick, on: :collection
    end
  end

  resources :notifications, only: %i[index] do
    post :mark_as_read, on: :collection
  end

  resources :organizations do
    member do
      get :confirm_destroy
      get :new_admin
      post :add_admin
      get :new_user
      post :add_user
    end

    resources :admins, only: :destroy, module: :organizations do
      get :confirm_destroy, on: :member
    end

    resources :users, only: %i[edit update destroy], module: :organizations do
      get :confirm_destroy, on: :member
      resource :invitation, only: :create
    end
  end

  resource :account_setup, only: %i[edit update]

  resources :instructions, only: %i[index show], param: :guide do
    delete :dismiss, on: :collection
  end

  namespace 'auth' do
    get '/:provider/callback', to: 'usos#create', as: :callback
    get 'failure', to: 'usos#failure', as: :failure
    resource :passwordless, only: %i[new create], controller: 'passwordless'
    get 'passwordless/verify', to: 'passwordless#verify', as: :passwordless_verify
    get 'passwordless/inbox', to: 'passwordless#inbox', as: :passwordless_inbox
    get 'teacher_invitations/:token', to: 'teacher_invitations#show', as: :teacher_invitation
  end

  get '/login', to: 'sessions#new', as: :login
  delete '/logout', to: 'sessions#destroy', as: :logout
  get '/home', to: 'home#index', as: :home

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get 'up' => 'rails/health#show', as: :rails_health_check

  # Defines the root path route ("/")
  root 'root#index'
end
