# frozen_string_literal: true

Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get 'up' => 'rails/health#show', as: :rails_health_check

  resources :books, param: :serial_number, only: %i[index show create destroy] do
    member do
      post :borrow
      post :return, action: :return_book
    end
  end
  resources :readers, only: %i[index create]
  resources :catalog_entries, param: :catalog_id, only: %i[index show]

  # API documentation (D-27): the OpenAPI file from rswag-api, Swagger UI from rswag-ui.
  mount Rswag::Api::Engine, at: '/api-docs' if defined?(Rswag::Api)
  mount Rswag::Ui::Engine, at: '/api-docs' if defined?(Rswag::Ui)

  # Staff interface (docs/09). Sits above the JSON catch-all; the JSON routes above are unchanged.
  root to: redirect('/ui')
  namespace :ui do
    root 'catalog_entries#index'
    resources :catalog_entries, param: :catalog_id, only: :show
    resources :books, param: :serial_number, only: %i[index show new create destroy] do
      member do
        post :borrow
        post :return, action: :return_book
      end
    end
    resources :readers, param: :card_number, only: %i[index show create] do
      get :lookup, on: :collection
      post :return, on: :member, action: :return_book
    end
    match '*path', to: 'base#not_found', via: :all
  end

  # Unknown paths get the JSON 404 envelope. Must stay last.
  match '*path', to: 'errors#not_found', via: :all
end
