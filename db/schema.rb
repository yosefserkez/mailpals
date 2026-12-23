# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_23_140000) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admin_actions", force: :cascade do |t|
    t.integer "admin_user_id", null: false
    t.string "admin_email", null: false
    t.string "action", null: false
    t.string "target_type"
    t.integer "target_id"
    t.json "details", default: {}, null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.index ["action"], name: "index_admin_actions_on_action"
    t.index ["admin_user_id"], name: "index_admin_actions_on_admin_user_id"
    t.index ["created_at"], name: "index_admin_actions_on_created_at"
    t.index ["target_type", "target_id"], name: "index_admin_actions_on_target"
  end

  create_table "analytics_events", force: :cascade do |t|
    t.string "name", null: false
    t.integer "user_id"
    t.integer "member_id"
    t.integer "club_id"
    t.integer "issue_id"
    t.datetime "created_at", null: false
    t.index ["issue_id"], name: "index_analytics_events_on_issue_id"
    t.index ["name", "created_at"], name: "index_analytics_events_on_name_and_created_at"
  end

  create_table "answer_drafts", force: :cascade do |t|
    t.integer "member_id", null: false
    t.integer "issue_question_id", null: false
    t.text "content"
    t.json "removed_image_ids", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.json "photo_captions", default: {}, null: false
    t.json "photo_order", default: [], null: false
    t.index ["issue_question_id"], name: "index_answer_drafts_on_issue_question_id"
    t.index ["member_id", "issue_question_id"], name: "index_answer_drafts_on_member_id_and_issue_question_id", unique: true
    t.index ["member_id"], name: "index_answer_drafts_on_member_id"
  end

  create_table "answers", force: :cascade do |t|
    t.integer "member_id", null: false
    t.integer "issue_question_id", null: false
    t.text "content"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.json "photo_captions", default: {}, null: false
    t.json "photo_order", default: [], null: false
    t.index ["issue_question_id"], name: "index_answers_on_issue_question_id"
    t.index ["member_id"], name: "index_answers_on_member_id"
  end

  create_table "broadcast_recipients", force: :cascade do |t|
    t.integer "broadcast_id", null: false
    t.integer "user_id", null: false
    t.string "status", default: "pending", null: false
    t.text "error"
    t.datetime "sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["broadcast_id", "status"], name: "index_broadcast_recipients_on_broadcast_id_and_status"
    t.index ["broadcast_id", "user_id"], name: "index_broadcast_recipients_on_broadcast_id_and_user_id", unique: true
    t.index ["broadcast_id"], name: "index_broadcast_recipients_on_broadcast_id"
    t.index ["user_id"], name: "index_broadcast_recipients_on_user_id"
  end

  create_table "broadcasts", force: :cascade do |t|
    t.string "subject", null: false
    t.text "body", null: false
    t.string "segment", default: "all", null: false
    t.integer "segment_days"
    t.string "status", default: "draft", null: false
    t.integer "created_by_id"
    t.integer "recipients_count", default: 0, null: false
    t.integer "sent_count", default: 0, null: false
    t.integer "failed_count", default: 0, null: false
    t.datetime "started_at"
    t.datetime "recipients_built_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_broadcasts_on_created_by_id"
    t.index ["status"], name: "index_broadcasts_on_status"
  end

  create_table "clubs", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.boolean "active"
    t.integer "default_number_questions"
    t.integer "delivery_time"
    t.integer "delivery_frequency"
    t.integer "delivery_day"
    t.string "invite_code"
    t.json "sections"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "timezone"
    t.integer "empty_issue_count", default: 0, null: false
    t.datetime "first_empty_issue_at"
    t.string "paused_reason"
    t.datetime "paused_at"
    t.boolean "show_stats", default: true, null: false
    t.integer "member_limit"
    t.boolean "one_off", default: false, null: false
    t.string "honoree_name"
    t.string "honoree_email"
    t.datetime "honoree_sent_at"
  end

  create_table "comments", force: :cascade do |t|
    t.text "content"
    t.integer "member_id", null: false
    t.integer "answer_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["answer_id"], name: "index_comments_on_answer_id"
    t.index ["member_id"], name: "index_comments_on_member_id"
  end

  create_table "events", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "action", null: false
    t.string "user_agent"
    t.string "ip_address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_events_on_user_id"
  end

  create_table "hidden_members", force: :cascade do |t|
    t.integer "hider_id", null: false
    t.integer "hidden_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["hidden_id"], name: "index_hidden_members_on_hidden_id"
    t.index ["hider_id", "hidden_id"], name: "index_hidden_members_on_hider_id_and_hidden_id", unique: true
    t.index ["hider_id"], name: "index_hidden_members_on_hider_id"
  end

  create_table "issue_questions", force: :cascade do |t|
    t.integer "issue_id", null: false
    t.string "section"
    t.string "title"
    t.text "prompt"
    t.text "kind"
    t.json "options"
    t.string "category"
    t.string "asked_by"
    t.integer "priority"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["issue_id"], name: "index_issue_questions_on_issue_id"
  end

  create_table "issue_skips", force: :cascade do |t|
    t.integer "member_id", null: false
    t.integer "issue_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["issue_id"], name: "index_issue_skips_on_issue_id"
    t.index ["member_id", "issue_id"], name: "index_issue_skips_on_member_id_and_issue_id", unique: true
  end

  create_table "issues", force: :cascade do |t|
    t.integer "club_id", null: false
    t.string "title"
    t.datetime "open_at"
    t.datetime "deliver_at"
    t.datetime "sent_at"
    t.json "sections"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["club_id"], name: "index_issues_on_club_id"
  end

  create_table "link_previews", force: :cascade do |t|
    t.string "url", null: false
    t.string "status", default: "pending", null: false
    t.string "title"
    t.string "description"
    t.string "site_name"
    t.string "image_url"
    t.datetime "fetched_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["url"], name: "index_link_previews_on_url", unique: true
  end

  create_table "members", force: :cascade do |t|
    t.string "display_name"
    t.integer "user_id", null: false
    t.integer "club_id", null: false
    t.datetime "invitation_sent_at"
    t.datetime "activated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "role", default: 0, null: false
    t.integer "invited_by_id"
    t.datetime "invitation_held_at"
    t.index ["club_id"], name: "index_members_on_club_id"
    t.index ["invited_by_id", "created_at"], name: "index_members_on_invited_by_id_and_created_at"
    t.index ["user_id"], name: "index_members_on_user_id"
  end

  create_table "nudges", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "member_id", null: false
    t.integer "issue_question_id", null: false
    t.datetime "sent_at", null: false
    t.datetime "opened_at"
    t.datetime "declined_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["issue_question_id"], name: "index_nudges_on_issue_question_id"
    t.index ["member_id"], name: "index_nudges_on_member_id"
    t.index ["user_id", "sent_at"], name: "index_nudges_on_user_id_and_sent_at"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "endpoint", null: false
    t.string "p256dh_key", null: false
    t.string "auth_key", null: false
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "questions", force: :cascade do |t|
    t.text "prompt"
    t.string "category"
    t.string "asked_by"
    t.integer "priority"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "sent_emails", force: :cascade do |t|
    t.string "mailer", null: false
    t.string "action"
    t.string "to", null: false
    t.string "subject"
    t.integer "user_id"
    t.integer "broadcast_id"
    t.string "message_id"
    t.datetime "created_at", null: false
    t.string "last_event"
    t.datetime "delivered_at"
    t.datetime "opened_at"
    t.datetime "clicked_at"
    t.datetime "bounced_at"
    t.datetime "complained_at"
    t.string "click_token"
    t.string "provider"
    t.index ["broadcast_id"], name: "index_sent_emails_on_broadcast_id"
    t.index ["click_token"], name: "index_sent_emails_on_click_token"
    t.index ["created_at"], name: "index_sent_emails_on_created_at"
    t.index ["mailer"], name: "index_sent_emails_on_mailer"
    t.index ["message_id"], name: "index_sent_emails_on_message_id"
    t.index ["user_id"], name: "index_sent_emails_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "user_agent"
    t.string "ip_address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "solid_errors", force: :cascade do |t|
    t.text "exception_class", null: false
    t.text "message", null: false
    t.text "severity", null: false
    t.text "source"
    t.datetime "resolved_at"
    t.string "fingerprint", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fingerprint"], name: "index_solid_errors_on_fingerprint", unique: true
    t.index ["resolved_at"], name: "index_solid_errors_on_resolved_at"
  end

  create_table "solid_errors_occurrences", force: :cascade do |t|
    t.integer "error_id", null: false
    t.text "backtrace"
    t.json "context"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["error_id"], name: "index_solid_errors_occurrences_on_error_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "username", null: false
    t.string "name"
    t.string "password_digest", null: false
    t.boolean "verified", default: false, null: false
    t.string "provider"
    t.string "uid"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "timezone"
    t.datetime "email_confirmed_at"
    t.datetime "marketing_opted_out_at"
    t.datetime "app_last_opened_at"
    t.json "dismissed_tips", default: [], null: false
    t.datetime "weekly_note_sent_at"
    t.datetime "weekly_note_opted_out_at"
    t.json "preferences", default: {}, null: false
    t.integer "club_limit"
    t.datetime "invites_held_at"
    t.datetime "invites_released_at"
    t.string "signup_source"
    t.string "signup_page"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "answer_drafts", "issue_questions"
  add_foreign_key "answer_drafts", "members"
  add_foreign_key "answers", "issue_questions"
  add_foreign_key "answers", "members"
  add_foreign_key "broadcast_recipients", "broadcasts", on_delete: :cascade
  add_foreign_key "broadcast_recipients", "users", on_delete: :cascade
  add_foreign_key "broadcasts", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "comments", "answers"
  add_foreign_key "comments", "members"
  add_foreign_key "events", "users"
  add_foreign_key "hidden_members", "members", column: "hidden_id"
  add_foreign_key "hidden_members", "members", column: "hider_id"
  add_foreign_key "issue_questions", "issues"
  add_foreign_key "issue_skips", "issues", on_delete: :cascade
  add_foreign_key "issue_skips", "members", on_delete: :cascade
  add_foreign_key "issues", "clubs"
  add_foreign_key "members", "clubs"
  add_foreign_key "members", "users"
  add_foreign_key "members", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "nudges", "issue_questions", on_delete: :cascade
  add_foreign_key "nudges", "members", on_delete: :cascade
  add_foreign_key "nudges", "users", on_delete: :cascade
  add_foreign_key "push_subscriptions", "users", on_delete: :cascade
  add_foreign_key "sent_emails", "users", on_delete: :nullify
  add_foreign_key "sessions", "users"
  add_foreign_key "solid_errors_occurrences", "solid_errors", column: "error_id"
end
