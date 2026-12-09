class AddClickTokenToSentEmails < ActiveRecord::Migration[8.1]
  def change
    add_column :sent_emails, :click_token, :string
    add_index :sent_emails, :click_token
  end
end
