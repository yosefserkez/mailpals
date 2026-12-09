class AddAppLastOpenedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :app_last_opened_at, :datetime
  end
end
