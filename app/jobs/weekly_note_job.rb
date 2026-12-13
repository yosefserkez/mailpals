# Runs hourly. Sends the Sunday note (WeeklyNote) to each member for whom it's Sunday
# 18:00 right now and who has something to answer.
class WeeklyNoteJob < ApplicationJob
  queue_as :default

  def perform
    User.where(weekly_note_opted_out_at: nil)
        .where(id: Member.active.joins(:club).merge(Club.active).select(:user_id))
        .find_each do |user|
      next unless WeeklyNote.new(user).due?

      user.update_column(:weekly_note_sent_at, Time.current)
      WeeklyNoteMailer.weekly_note(user).deliver_later
    rescue StandardError => error
      Rails.error.report(error, context: { user_id: user.id })
    end
  end
end
