# frozen_string_literal: true

Rails.application.routes.draw do
  namespace :current_user do
    resources :reports, only: %i(index)
    resources :products, only: %i(index)
    resources :watches, only: %i(index)
    resources :bookmarks, only: %i(index destroy)
    resources :access_tokens, only: %i[index new create destroy]
    resources :passkeys, only: %i[index create destroy] do
      post :options, on: :collection
    end
    get '/bookmarks/dashboard', to: 'bookmarks#dashboard'
  end
end
