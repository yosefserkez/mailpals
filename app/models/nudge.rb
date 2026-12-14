# One answer nudge: a phone notification that asked a member one question (NudgePlanner).
# The log is how the planner paces nudges and learns: when it last nudged, which
# questions it already asked, which ones were opened, and which were turned down.
class Nudge < ApplicationRecord
  belongs_to :user
  belongs_to :member
  belongs_to :issue_question

  # "Not this one" on the notification. Used once: turning it down voids the token.
  generates_token_for :decline, expires_in: 30.days do
    declined_at
  end

  scope :recent_first, -> { order(sent_at: :desc, id: :desc) }

  # Ignored: never opened, never turned down, and its question still has no real answer
  # saved since. A grace hour lets a fresh nudge get its chance.
  def ignored?(at = Time.current)
    return false if opened_at || declined_at || sent_at > at - 1.hour

    !Answer.answered.where(member_id: member_id, issue_question_id: issue_question_id)
           .where(updated_at: sent_at..).exists?
  end

  def open!
    update!(opened_at: Time.current) unless opened_at
  end

  def decline!
    update!(declined_at: Time.current)
  end
end
