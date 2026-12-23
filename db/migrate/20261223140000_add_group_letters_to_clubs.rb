# A group letter is a club that runs once, for one person (GroupLetter, HonoreeLetter).
class AddGroupLettersToClubs < ActiveRecord::Migration[8.1]
  def change
    add_column :clubs, :one_off, :boolean, default: false, null: false
    add_column :clubs, :honoree_name, :string
    add_column :clubs, :honoree_email, :string
    add_column :clubs, :honoree_sent_at, :datetime
  end
end
