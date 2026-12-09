class CreateAnalyticsEvents < ActiveRecord::Migration[8.1]
  # No foreign keys: deleting a member, club or issue must not fail on its old events.
  def change
    create_table :analytics_events do |t|
      t.string :name, null: false
      t.integer :user_id
      t.integer :member_id
      t.integer :club_id
      t.integer :issue_id
      t.datetime :created_at, null: false
    end
    add_index :analytics_events, [ :name, :created_at ]
    add_index :analytics_events, :issue_id
  end
end
