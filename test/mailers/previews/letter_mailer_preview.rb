# Preview at http://localhost:3000/rails/mailers/letter_mailer. Any answered issue stands in
# for a group letter when the database has none; nothing is saved.
class LetterMailerPreview < ActionMailer::Preview
  # To the person it's for.
  def letter
    LetterMailer.letter(issue)
  end

  # The owner's copy when nobody gave an address.
  def to_pass_on
    LetterMailer.to_pass_on(issue.club.owner, issue, :no_address)
  end

  def nobody_wrote
    LetterMailer.nobody_wrote(issue.club.owner, issue)
  end

  private

  def issue
    @issue ||= begin
      answered = Issue.where(id: Answer.answered.joins(:issue_question).select("issue_questions.issue_id"))
      found = answered.joins(:club).merge(Club.where.not(honoree_name: nil)).last || answered.last || Issue.last
      found.club.honoree_name ||= "Ruth"
      found.club.honoree_email ||= "ruth@example.org"
      found
    end
  end
end
