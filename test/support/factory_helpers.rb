# Plain-Ruby factories. They go through the models (and their callbacks) the same way
# the controllers do, so a club gets its generated issues and issue questions.
module FactoryHelpers
  def create_user(name: "Test User", email: nil, password: "password123", **attrs)
    email ||= "user#{SecureRandom.hex(4)}@example.com"
    User.create!(name: name, email: email, password: password, verified: true,
                 timezone: "Eastern Time (US & Canada)", **attrs)
  end

  # A listed admin still needs a confirmed email to pass the admin gate.
  def create_admin(email: "admin@example.com")
    create_user(email: email, name: "Admin", email_confirmed_at: Time.current)
  end

  # Mirrors ClubsController#create.
  def create_club(owner: create_user, title: "Book Club", **attrs)
    club = Club.new(title: title, timezone: "Eastern Time (US & Canada)", **attrs)
    club.members.build(user: owner, role: :owner, activated_at: Time.current, display_name: owner.name)
    club.save!
    club
  end

  # Mirrors LettersController#create: a club that runs once, for one person.
  def create_letter(owner: create_user, honoree_name: "Ruth", honoree_email: "ruth@example.org", occasion: "birthday", days: 10)
    letter = GroupLetter.new(owner: owner, honoree_name: honoree_name, honoree_email: honoree_email, occasion: occasion,
                             timezone: "Eastern Time (US & Canada)",
                             goes_out_on: Time.current.in_time_zone("Eastern Time (US & Canada)").to_date + days)
    letter.save || raise(ArgumentError, letter.errors.full_messages.to_sentence)
    letter.club
  end

  def add_member(club, user = create_user, role: :member, active: true)
    club.members.create!(user: user, role: role, display_name: user.name,
                         activated_at: (Time.current if active))
  end

  def current_issue_for(club)
    club.current_issue || flunk("expected #{club.title} to have an in-progress issue")
  end

  def question_for(issue)
    issue.questions.first || flunk("expected #{issue.title} to have a generated question")
  end

  # Answers to a sent issue are final, so history for a sent issue is written as if it
  # came in just before the issue went out.
  def create_answer(member, issue_question, content: "My answer")
    issue = issue_question.issue
    sent_at = issue.sent_at
    issue.update_column(:sent_at, nil) if sent_at
    Answer.create!(member: member, issue_question: issue_question, content: content)
  ensure
    issue&.update_column(:sent_at, sent_at) if sent_at
  end

  def create_comment(member, answer, content: "Nice answer!")
    Comment.create!(member: member, answer: answer, content: content)
  end
end
