# One outgoing email, recorded after delivery.
class SentEmail < ApplicationRecord
  belongs_to :user, optional: true
end
