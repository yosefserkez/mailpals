class CreateAdminActions < ActiveRecord::Migration[8.0]
  def change
    create_table :admin_actions do |t|
      # Plain integer, no foreign key: the audit trail must outlive the admin's account.
      t.integer :admin_user_id, null: false
      t.string :admin_email, null: false
      t.string :action, null: false
      t.references :target, polymorphic: true, index: true
      t.json :details, null: false, default: {}
      t.string :ip_address
      t.string :user_agent
      t.datetime :created_at, null: false
    end
    add_index :admin_actions, :admin_user_id
    add_index :admin_actions, :action
    add_index :admin_actions, :created_at
  end
end
