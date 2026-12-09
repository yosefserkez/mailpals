class AddWindDownToClubs < ActiveRecord::Migration[8.1]
  def change
    add_column :clubs, :empty_issue_count, :integer, default: 0, null: false
    add_column :clubs, :first_empty_issue_at, :datetime
    add_column :clubs, :paused_reason, :string
    add_column :clubs, :paused_at, :datetime
  end
end
