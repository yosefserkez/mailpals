class CreateBroadcasts < ActiveRecord::Migration[8.0]
  def change
    create_table :broadcasts do |t|
      t.string :subject, null: false
      t.text :body, null: false
      t.string :segment, null: false, default: "all"
      t.integer :segment_days
      t.string :status, null: false, default: "draft"
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.integer :recipients_count, null: false, default: 0
      t.integer :sent_count, null: false, default: 0
      t.integer :failed_count, null: false, default: 0
      t.datetime :started_at
      t.datetime :recipients_built_at
      t.datetime :finished_at
      t.timestamps
    end
    add_index :broadcasts, :status

    create_table :broadcast_recipients do |t|
      t.references :broadcast, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :status, null: false, default: "pending"
      t.text :error
      t.datetime :sent_at
      t.timestamps
    end
    add_index :broadcast_recipients, [ :broadcast_id, :user_id ], unique: true
    add_index :broadcast_recipients, [ :broadcast_id, :status ]
  end
end
