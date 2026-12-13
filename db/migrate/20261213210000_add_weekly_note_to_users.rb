class AddWeeklyNoteToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :weekly_note_sent_at, :datetime
    add_column :users, :weekly_note_opted_out_at, :datetime
  end
end
