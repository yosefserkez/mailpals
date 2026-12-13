class AddDismissedTipsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :dismissed_tips, :json, default: [], null: false
  end
end
