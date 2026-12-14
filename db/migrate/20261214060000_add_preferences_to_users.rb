# One JSON home for small per-member choices (the photo layout first), and how often they
# change, so we can see which one members prefer.
class AddPreferencesToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :preferences, :json, null: false, default: {}
  end
end
