# Which mail provider sent each email (MailProviders). Rows from before are Resend's.
class AddProviderToSentEmails < ActiveRecord::Migration[8.1]
  def change
    add_column :sent_emails, :provider, :string
  end
end
