Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    resources :products, only: [ :index, :show, :create, :update, :destroy ]

    resources :carts, only: [ :create, :show ] do
      resources :cart_items, only: [ :create, :update, :destroy ]
    end

    post "carts/:cart_id/checkout", to: "checkouts#create"

    resources :orders, only: [ :index, :show ]

    namespace :v1 do
      post "auth/google", to: "auth#google"
      post "auth/register", to: "auth#register"
      post "auth/login", to: "auth#login"
      get "auth/me", to: "auth#me"
      delete "auth/logout", to: "auth#logout"
      get "auth/verify_email", to: "auth#verify_email"
      post "auth/resend_verification", to: "auth#resend_verification"
    end
  end
end
