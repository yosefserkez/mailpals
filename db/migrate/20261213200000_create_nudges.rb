class CreateNudges < ActiveRecord::Migration[8.1]
  def change
    create_table :nudges do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :member, null: false, foreign_key: { on_delete: :cascade }
      t.references :issue_question, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :sent_at, null: false
      t.datetime :opened_at
      t.datetime :declined_at
      t.timestamps
    end
    add_index :nudges, [ :user_id, :sent_at ]
  end
end
