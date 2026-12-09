class AddAdminFieldsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :email_confirmed_at, :datetime
    add_column :users, :marketing_opted_out_at, :datetime
  end
end
