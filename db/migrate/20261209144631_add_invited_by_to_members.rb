class AddInvitedByToMembers < ActiveRecord::Migration[8.1]
  def change
    add_reference :members, :invited_by, null: true, index: false, foreign_key: { to_table: :users, on_delete: :nullify }
    add_index :members, [ :invited_by_id, :created_at ]
  end
end
