# One outgoing email, recorded after delivery.
class SentEmail < ApplicationRecord
  belongs_to :user, optional: true

  scope :recent, -> { order(created_at: :desc, id: :desc) }
end
