# frozen_string_literal: true

Rails.application.routes.draw do
  namespace :admin do
    get 'performance', to: 'performance#index', as: :performance
    root to: "home#index", as: :root
    resources :companies, except: %i(show)
    resources :users, only: %i(index show edit update destroy) do
      resource :password, only: %i(edit update), controller: "users/password"
      resource :practice_progress, only: %i(show create), controller: "users/practice_progress"
      resources :practice_progress_batches, only: %i(create), controller: "users/practice_progress_batches"
    end
    resources :campaigns, only: %i(new create index edit update)
    resources :inquiries, only: %i(index show)
    resources :corporate_training_inquiries, only: %i(index show)
    resources :invitation_url, only: %i(index)
    resources :faqs, only: %i(index new create show edit update destroy)
    resources :faq_categories, only: %i(index new create edit update destroy) do
      resources :faqs, only: %i(index update), controller: 'faq_categories/faqs'
    end
    resources :grant_course_applications, only: %i(index show)
    resources :course_diffs, only: %i(index show)
    resources :course_links, only: %i(index)
    resources :course_filings do
      resource :snapshot, only: %i(update), controller: "course_filings/snapshots"
      resource :submission, only: %i(create destroy), controller: "course_filings/submissions"
      resource :material_pages, only: %i(create), controller: "course_filings/material_pages"
    end
    resources :embedding_status, only: %i(index)
    resources :ai_prompts, only: %i(index edit update), param: :key
  end
end
