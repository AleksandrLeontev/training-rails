Rails.application.routes.draw do
  root "tasks#index"

  get "login", to: "sessions#new"
  post "session", to: "sessions#create"
  delete "session", to: "sessions#destroy"
  patch "settings/transport", to: "transport_settings#update", as: :transport_setting

  resources :tasks, only: %i[index new create] do
    member do
      patch :take
      patch :solve
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
