# "Not this time": a member sits out one issue. Reminders, nudges, the Sunday note, Up next
# and the badge stop asking about it, and the newsletter still comes. A real answer always
# wins: saving one removes the skip (Answer). It's between the member and MailPals: never
# show it to anyone else, owners and admins included, and never log it as an event.
class IssueSkip < ApplicationRecord
  belongs_to :member
  belongs_to :issue

  scope :for_user, ->(user) { where(member_id: user.members.select(:id)) }

  # Does nothing for a member who already answered: nobody asks them anymore.
  def self.sit_out!(member, issue)
    find_or_create_by!(member: member, issue: issue) unless issue.answered_by?(member)
  end

  def self.undo!(member, issue)
    where(member: member, issue: issue).delete_all
  end
end
