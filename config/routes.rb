Rails.application.routes.draw do
  # Canonical domain: permanently redirect the www host to https://mailpals.net,
  # preserving the full path and query string.
  constraints(host: "www.mailpals.net") do
    match "(*path)", via: :all, to: redirect(status: 301) { |_params, request|
      "https://mailpals.net#{request.fullpath}"
    }
  end

  mount MissionControl::Jobs::Engine, at: "/jobs"
  mount SolidErrors::Engine, at: "/admin/errors"

  root "pages#landing"

  get "group-letter", to: "pages#group_letter", as: :group_letter, format: false

  # The public pages for people who search. Guide and QuestionPack list them; the sitemap reads both.
  get "guides", to: "guides#index", format: false
  get "guides/:slug", to: "guides#show", as: :guide, format: false
  get "questions", to: "question_packs#index", as: :question_packs, format: false
  get "questions/:slug", to: "question_packs#show", as: :question_pack, format: false
  get "sitemap.xml", to: "sitemaps#show", as: :sitemap, format: false, defaults: { format: "xml" }

  get  "sign_in", to: "sessions#new"
  post "sign_in", to: "sessions#create"
  get  "sign_up", to: "registrations#new"
  post "sign_up", to: "registrations#create"
  get "join/:invite_code", to: "clubs#join_by_code", as: :join_by_code
  post "join/:invite_code", to: "clubs#join"
  post "join/:invite_code/request", to: "join_requests#create", as: :join_request
  resources :sessions, only: [ :index, :destroy ]
  resource  :account, only: :show
  resource  :up_next, only: :create, controller: "up_next"
  post "tips/:tip/dismissal", to: "tip_dismissals#create", as: :tip_dismissal
  resource :preferences, only: :update
  post "nudges/:token/decline", to: "nudge_declines#create", as: :decline_nudge
  resource  :password, only: [ :edit, :update ]
  namespace :identity do
    resource :email,              only: [ :edit, :update ]
    resource :email_verification, only: [ :show, :create ]
    resource :password_reset,     only: [ :new, :edit, :create, :update ]
  end
  namespace :authentications do
    resources :events, only: :index
  end
  get  "/auth/failure",            to: "sessions/omniauth#failure"
  get  "/auth/:provider/callback", to: "sessions/omniauth#create"
  post "/auth/:provider/callback", to: "sessions/omniauth#create"
  # Sign in as any user. Development only: the route does not exist in production.
  post "users/:user_id/masquerade", to: "masquerades#create", as: :user_masquerade if Rails.env.development?
  post "accept_invitation/:club_id", to: "members#accept", as: :accept_invitation
  delete "deny_invitation/:club_id", to: "members#deny", as: :deny_invitation
  get  "unsubscribe/marketing/:token", to: "marketing_unsubscribes#show", as: :marketing_unsubscribe
  post "unsubscribe/marketing/:token", to: "marketing_unsubscribes#create"
  get    "unsubscribe/weekly/:token", to: "weekly_note_unsubscribes#show", as: :weekly_note_unsubscribe
  post   "unsubscribe/weekly/:token", to: "weekly_note_unsubscribes#create"
  delete "unsubscribe/weekly/:token", to: "weekly_note_unsubscribes#destroy"
  get "unsubscribe/:token", to: "members#unsubscribe", as: :unsubscribe_club
  delete "unsubscribe/:token", to: "members#process_unsubscribe", as: :process_unsubscribe
  resource :push_subscription, only: %i[ create destroy ]
  resource :time_zone, only: :update
  resource :share, only: %i[ show create update destroy ]
  resource :app_handoff, only: :create do
    post :claim
  end
  get  "wake/:token", to: "club_wakeups#show", as: :club_wakeup
  post "wake/:token", to: "club_wakeups#create"
  get  "answer/:token", to: "answer_links#show", as: :answer_link
  post "answer/:token", to: "answer_links#create"
  patch  "answer/:token/draft", to: "answer_drafts#update", as: :answer_link_draft
  delete "answer/:token/draft", to: "answer_drafts#destroy"
  post   "answer/:token/photos", to: "answer_photos#create", as: :answer_link_photos
  delete "answer/:token/photos/:id", to: "answer_photos#destroy", as: :answer_link_photo

  # Sit out one issue ("not this time"), with the same token as the answer link.
  get    "skip/:token", to: "issue_skips#show", as: :skip_link
  post   "skip/:token", to: "issue_skips#create"
  delete "skip/:token", to: "issue_skips#destroy"

  resources :letters, only: %i[ new create ]

  resources :clubs do
    get "random_question", on: :member
    post "keep_going", on: :member
    resources :members do
      member do
        patch :change_role
        post :resend_invitation
      end
    end
    resources :issues do
      resources :issue_questions
      resources :answers do
        resources :comments, only: [ :create ]
      end
      post "deliver", to: "issues#deliver", as: :deliver
      post "reply", to: "answers#create", as: :reply
      get "reply", to: "answers#new", as: :new_reply
      get "reply/edit", to: "answers#edit", as: :edit_reply
      get    "reply/skip", to: "issue_skips#show", as: :skip
      post   "reply/skip", to: "issue_skips#create"
      delete "reply/skip", to: "issue_skips#destroy"
      patch  "reply/draft", to: "answer_drafts#update", as: :reply_draft
      delete "reply/draft", to: "answer_drafts#destroy"
      post   "reply/photos", to: "answer_photos#create", as: :reply_photos
      delete "reply/photos/:id", to: "answer_photos#destroy", as: :reply_photo
    end
    resources :questions, only: [ :index, :show ]
    scope module: :clubs do
      resources :photos, only: :index
      resources :answers, only: :index
    end
  end

  post "webhooks/resend", to: "webhooks/resend#create", as: :resend_webhook
  post "webhooks/mailjet/:token", to: "webhooks/mailjet#create", as: :mailjet_webhook
  post "webhooks/brevo/:token", to: "webhooks/brevo#create", as: :brevo_webhook

  namespace :admin do
    root "dashboard#show"
    resource :confirmation, only: :show
    resource :system, only: :show, controller: "system"
    resources :audit_logs, only: :index
    resources :users, only: [ :index, :show, :edit, :update, :destroy ] do
      member do
        post :send_password_reset
        post :release_invites
        post :delete_held_invites
      end
      resource :sessions, only: :destroy, controller: "user_sessions"
      resource :impersonation, only: :create
    end
    resources :clubs, only: [ :index, :show, :edit, :update, :destroy ]
    resources :members, only: [ :update, :destroy ]
    resources :issues, only: [ :index, :show ] do
      member { post :deliver }
    end
    resources :sent_emails, only: [ :index, :show ] do
      member { post :refresh_status }
    end
    resources :broadcasts do
      member do
        get :preview
        post :test_send
        post :deliver
        post :resume
      end
      collection { get :recipient_count }
    end
    resources :questions, except: :show
  end
  delete "impersonation", to: "impersonation_exits#destroy", as: :impersonation_exit

  # resources :users
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/*
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  # Defines the root path route ("/")
  # root "posts#index"

  resources :updates, only: [ :index, :show ]
end
