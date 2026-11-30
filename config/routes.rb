require "ruby_event_store/browser/app"
require "sidekiq/web"

Rails.application.routes.draw do
  mount Sidekiq::Web => "/sidekiq" if Rails.env.development?
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"

  if Rails.env.development?
    mount RubyEventStore::Browser::App.for(
      event_store_locator: -> { Rails.configuration.event_store }
    ) => "/res"
  end

  root "events#index"
  resources :events, only: :index do
    post "votes/:direction", to: "votes#create", as: :vote, constraints: { direction: /up|down/ }
  end
end
