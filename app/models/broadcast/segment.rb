# Recipient groups for marketing broadcasts. Opted-out users are always excluded.
module Broadcast::Segment
  DEFAULT_DAYS = 30

  LABELS = {
    "all" => "All users",
    "active_club_members" => "Members of an active club",
    "club_managers" => "Club owners and admins",
    "recently_active" => "Signed in within N days",
    "no_clubs" => "Users in no club"
  }.freeze

  KEYS = LABELS.keys.freeze

  def self.users(key, days: nil)
    base =
      case key
      when "all" then User.all
      when "active_club_members"
        User.where(id: Member.active.joins(:club).merge(Club.active).select(:user_id))
      when "club_managers"
        User.where(id: Member.where(role: [ :owner, :admin ]).select(:user_id))
      when "recently_active"
        User.where(id: Session.where(created_at: days_for(days).days.ago..).select(:user_id))
      when "no_clubs"
        User.where.not(id: Member.select(:user_id))
      else
        raise ArgumentError, "Unknown segment: #{key.inspect}"
      end
    base.marketable
  end

  def self.days_for(days)
    (days.presence || DEFAULT_DAYS).to_i
  end

  def self.label(key, days: nil)
    return "Signed in within #{days_for(days)} days" if key == "recently_active"

    LABELS.fetch(key, key)
  end
end
