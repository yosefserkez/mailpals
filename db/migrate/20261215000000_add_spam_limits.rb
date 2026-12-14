# Spam prevention (docs/plans/2026-12-15-0000-feat-spam-prevention-plan.md).
# All columns are nullable: nil means the default limit, so existing clubs and users
# keep working exactly as before.
class AddSpamLimits < ActiveRecord::Migration[8.1]
  def change
    # An admin can let one club have more than InviteLimits::MAX_MEMBERS_PER_CLUB members.
    add_column :clubs, :member_limit, :integer
    # An admin can let one user own more clubs than ClubLimits allows.
    add_column :users, :club_limit, :integer
    # Set when a user's invitations are held for review; cleared when an admin releases them.
    add_column :users, :invites_held_at, :datetime
    # When an admin last released this user's invitations: the hold check only counts
    # invitations sent after it, so a release isn't undone by the same old invitations.
    add_column :users, :invites_released_at, :datetime
    # A held invitation: saved, but its email waits for an admin.
    add_column :members, :invitation_held_at, :datetime
  end
end
