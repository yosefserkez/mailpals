class AddShowStatsToClubs < ActiveRecord::Migration[8.1]
  def change
    add_column :clubs, :show_stats, :boolean, default: true, null: false
  end
end
