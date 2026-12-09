class AddDeliveryEventsToSentEmails < ActiveRecord::Migration[8.1]
  def change
    change_table :sent_emails, bulk: true do |t|
      t.string :last_event
      t.datetime :delivered_at
      t.datetime :opened_at
      t.datetime :clicked_at
      t.datetime :bounced_at
      t.datetime :complained_at
      t.index :message_id
    end
  end
end
