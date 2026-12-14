# Preview at http://localhost:3000/rails/mailers/weekly_note_mailer
class WeeklyNoteMailerPreview < ActionMailer::Preview
  # Someone with an open issue still waiting for them.
  def weekly_note
    user = User.where(id: Member.active.select(:user_id)).find { |u| WeeklyNote.new(u).worth_sending? } || User.first
    WeeklyNoteMailer.weekly_note(user)
  end
end
