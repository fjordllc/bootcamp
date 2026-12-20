# frozen_string_literal: true

Rails.application.routes.draw do
  namespace :mentor do
    root to: "home#index", as: :root
    resources :categories do
      resources :practices, only: %i(index), controller: "categories/practices"
    end
    resources :practices, only: %i(index new edit create update destroy) do
      resources :coding_tests, only: %i(index), controller: "practices/coding_tests"
      resource :practice_quiz, only: %i(show new create edit update destroy), controller: "practices/practice_quiz" do
        resources :questions, only: %i(new create edit update destroy), controller: "practices/practice_quiz/questions"
      end
      resource :submission_answer, only: %i(new edit create update destroy), controller: "practices/submission_answer"
    end
    resources :coding_tests, only: %i(index new edit create update destroy)
    resources :courses, only: %i(index new edit create update) do
      resources :categories, only: %i(index), controller: "courses/categories"
    end
    resources :survey_questions, except: %i(show destroy)
  resources :surveys do
    resources :survey_questions, only: %i(index), controller: "surveys/survey_question_listings"
    resources :survey_answers, only: %i(index show), controller: "surveys/survey_answers"
    resource :survey_result, only: %i(show), controller: "surveys/survey_result"
  end
    resources :buzzes, except: %i[show]
  end
end
