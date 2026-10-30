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

ActiveRecord::Schema[8.1].define(version: 2026_10_30_160000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "chats", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "objective_id"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["objective_id"], name: "index_chats_on_objective_id"
    t.index ["user_id"], name: "index_chats_on_user_id"
  end

  create_table "events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.jsonb "properties", default: {}, null: false
    t.bigint "user_id", null: false
    t.index ["name", "created_at"], name: "index_events_on_name_and_created_at"
    t.index ["user_id"], name: "index_events_on_user_id"
  end

  create_table "intentions", force: :cascade do |t|
    t.datetime "at"
    t.datetime "created_at", null: false
    t.string "place"
    t.bigint "step_id", null: false
    t.index ["step_id"], name: "index_intentions_on_step_id"
  end

  create_table "messages", force: :cascade do |t|
    t.bigint "chat_id", null: false
    t.text "content"
    t.datetime "created_at", null: false
    t.string "role"
    t.datetime "updated_at", null: false
    t.index ["chat_id"], name: "index_messages_on_chat_id"
  end

  create_table "objectives", force: :cascade do |t|
    t.text "bilan"
    t.string "categorie"
    t.datetime "created_at", null: false
    t.text "description"
    t.integer "llm_attempts", default: 0, null: false
    t.integer "llm_duration_ms"
    t.jsonb "llm_response"
    t.boolean "partage", default: false, null: false
    t.boolean "principal", default: false, null: false
    t.integer "progress", default: 0
    t.integer "rang"
    t.boolean "soutien_ferme", default: false, null: false
    t.string "status", default: "in_creation"
    t.datetime "termine_at"
    t.string "title"
    t.string "trophee"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["partage"], name: "index_objectives_on_partage"
    t.index ["user_id"], name: "index_objectives_on_user_id"
    t.index ["user_id"], name: "index_objectives_on_user_id_principal", unique: true, where: "principal"
  end

  create_table "offres", force: :cascade do |t|
    t.string "categorie"
    t.datetime "created_at", null: false
    t.date "debut"
    t.date "fin"
    t.string "intitule", null: false
    t.string "partenaire", null: false
    t.integer "seuil_points", default: 0, null: false
    t.text "texte", null: false
    t.datetime "updated_at", null: false
    t.index ["categorie", "seuil_points"], name: "index_offres_on_categorie_and_seuil_points"
  end

  create_table "proposition_votes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "proposition_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["proposition_id", "user_id"], name: "index_proposition_votes_on_proposition_id_and_user_id", unique: true
    t.index ["proposition_id"], name: "index_proposition_votes_on_proposition_id"
    t.index ["user_id"], name: "index_proposition_votes_on_user_id"
  end

  create_table "propositions", force: :cascade do |t|
    t.string "categorie"
    t.datetime "created_at", null: false
    t.string "kind", default: "defi", null: false
    t.string "status", default: "en_vote", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.integer "votes_count", default: 0, null: false
    t.index ["status", "votes_count"], name: "index_propositions_on_status_and_votes_count"
    t.index ["user_id"], name: "index_propositions_on_user_id"
  end

  create_table "reponses", force: :cascade do |t|
    t.text "aide"
    t.jsonb "contenus", default: [], null: false
    t.datetime "created_at", null: false
    t.string "lien"
    t.integer "lien_duree"
    t.string "lien_titre"
    t.text "mot"
    t.text "piste"
    t.boolean "relue", default: true, null: false
    t.bigint "step_id", null: false
    t.string "verdict", null: false
    t.index ["step_id"], name: "index_reponses_on_step_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.bigint "channel_hash", null: false
    t.datetime "created_at", null: false
    t.binary "payload", null: false
    t.index ["channel"], name: "index_solid_cable_messages_on_channel"
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", null: false
    t.datetime "created_at", null: false
    t.binary "key", null: false
    t.bigint "key_hash", null: false
    t.binary "value", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "steps", force: :cascade do |t|
    t.jsonb "champs"
    t.datetime "created_at", null: false
    t.boolean "done", default: false
    t.datetime "done_at"
    t.integer "duration_min"
    t.text "goal"
    t.string "kind"
    t.string "mot_cle"
    t.bigint "objective_id", null: false
    t.text "obstacle"
    t.bigint "parent_id"
    t.integer "position", default: 1
    t.datetime "postponed_until"
    t.text "quick_fix"
    t.jsonb "recompenses", default: [], null: false
    t.string "substeps_status"
    t.string "title"
    t.datetime "updated_at", null: false
    t.integer "xp_reward"
    t.index ["objective_id"], name: "index_steps_on_objective_id"
    t.index ["parent_id"], name: "index_steps_on_parent_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "anonymous_token"
    t.datetime "created_at", null: false
    t.string "display_name"
    t.string "email"
    t.string "encrypted_password", default: "", null: false
    t.string "first_name"
    t.datetime "inscrit_at"
    t.string "last_name"
    t.datetime "last_relance_at"
    t.bigint "last_relance_step_id"
    t.boolean "majeur", default: false, null: false
    t.boolean "nouvelles_ok", default: false, null: false
    t.datetime "nouvelles_ok_at"
    t.boolean "offres_ok", default: false, null: false
    t.datetime "onboarded_at"
    t.boolean "relance_active", default: false, null: false
    t.integer "relance_heure"
    t.integer "relance_jour"
    t.string "relance_token"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.string "source_inscription"
    t.string "theme_ui"
    t.integer "total_xp", default: 0
    t.datetime "updated_at", null: false
    t.string "variante", default: "B", null: false
    t.index ["anonymous_token"], name: "index_users_on_anonymous_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["relance_token"], name: "index_users_on_relance_token", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "chats", "objectives"
  add_foreign_key "chats", "users"
  add_foreign_key "events", "users"
  add_foreign_key "intentions", "steps"
  add_foreign_key "messages", "chats"
  add_foreign_key "objectives", "users"
  add_foreign_key "proposition_votes", "propositions"
  add_foreign_key "proposition_votes", "users"
  add_foreign_key "propositions", "users"
  add_foreign_key "reponses", "steps"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "steps", "objectives"
  add_foreign_key "steps", "steps", column: "parent_id"
end
