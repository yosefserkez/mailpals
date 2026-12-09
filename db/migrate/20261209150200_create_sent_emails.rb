class CreateSentEmails < ActiveRecord::Migration[8.0]
  def change
    create_table :sent_emails do |t|
      t.string :mailer, null: false
      t.string :action
      t.string :to, null: false
      t.string :subject
      t.references :user, foreign_key: { on_delete: :nullify }
      t.integer :broadcast_id
      t.string :message_id
      t.datetime :created_at, null: false
    end
    add_index :sent_emails, :broadcast_id
    add_index :sent_emails, :mailer
    add_index :sent_emails, :created_at
  end
end
