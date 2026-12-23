Rails.application.routes.draw do
  # Health check for kamal-proxy. Rails::HealthController inherits from
  # ActionController::Base, not ApplicationController, so it skips the login filters.
  get '/up' => 'rails/health#show', as: :rails_health_check

  resources :thoughts
  resources :categories
  resources :books


  root 'welcome#index'

  get '/login' => 'sessions#new'
  post '/login' => 'sessions#create'
  # Not a GET: Turbo prefetches links on hover, and a GET link signed people
  # out whenever the pointer passed over it.
  delete '/logout' => 'sessions#destroy', as: "logout"
  get '/change_password' => 'users#edit', as: 'change_password'
  get '/register' => 'users#register', as: 'register'
  get '/inactive' => 'users#inactive', as: 'inactive'
  post '/confirm_user' => 'users#confirm', as: 'confirm'
  get '/about' => 'welcome#about', as: 'about'
  patch '/locale' => 'locales#update', as: 'locale'
  patch '/book_view' => 'book_views#update', as: 'book_view'
  resources :users

  # The priority is based upon order of creation: first created -> highest priority.
  # See how all your routes lay out with "rake routes".

  # You can have the root of your site routed with "root"
  # root 'welcome#index'

  # Example of regular route:
  #   get 'products/:id' => 'catalog#view'

  # Example of named route that can be invoked with purchase_url(id: product.id)
  #   get 'products/:id/purchase' => 'catalog#purchase', as: :purchase

  # Example resource route (maps HTTP verbs to controller actions automatically):
  #   resources :products

  # Example resource route with options:
  #   resources :products do
  #     member do
  #       get 'short'
  #       post 'toggle'
  #     end
  #
  #     collection do
  #       get 'sold'
  #     end
  #   end

  # Example resource route with sub-resources:
  #   resources :products do
  #     resources :comments, :sales
  #     resource :seller
  #   end

  # Example resource route with more complex sub-resources:
  #   resources :products do
  #     resources :comments
  #     resources :sales do
  #       get 'recent', on: :collection
  #     end
  #   end

  # Example resource route with concerns:
  #   concern :toggleable do
  #     post 'toggle'
  #   end
  #   resources :posts, concerns: :toggleable
  #   resources :photos, concerns: :toggleable

  # Example resource route within a namespace:
  #   namespace :admin do
  #     # Directs /admin/products/* to Admin::ProductsController
  #     # (app/controllers/admin/products_controller.rb)
  #     resources :products
  #   end
end
