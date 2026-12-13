require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "generates a username from the email and normalizes email" do
    user = User.create!(name: "Zed", email: "  Zed.Smith@Example.COM ", password: "secret123")
    assert_equal "zed.smith@example.com", user.email
    assert_equal "zed_smith", user.username
  end

  test "username collisions get a numeric suffix" do
    User.create!(email: "sam@one.com", password: "secret123")
    second = User.create!(email: "sam@two.com", password: "secret123")
    assert_equal "sam_2", second.username
  end

  test "defaults timezone on create" do
    user = User.create!(email: "tz@example.com", password: "secret123")
    assert_equal Time.zone.name, user.timezone
  end

  test "validates email format, uniqueness and password length" do
    assert_not User.new(email: "not-an-email", password: "secret123").valid?
    assert_not User.new(email: "alice@example.com", password: "secret123").valid?
    user = User.new(email: "short@example.com", password: "123")
    assert_not user.valid?
    assert user.errors.of_kind?(:password, :too_short)
  end

  test "rejects unknown timezones" do
    assert_not User.new(email: "x@example.com", password: "secret123", timezone: "Mars/Olympus").valid?
  end

  test "authenticate_by and token round trips" do
    alice = users(:alice)
    assert_equal alice, User.authenticate_by(email: "alice@example.com", password: "password123")
    assert_nil User.authenticate_by(email: "alice@example.com", password: "nope")
    assert_equal alice, User.find_by_token_for(:password_reset, alice.generate_token_for(:password_reset))
    assert_equal alice, User.find_by_token_for(:email_verification, alice.generate_token_for(:email_verification))
  end

  test "changing email unverifies and records an event" do
    alice = users(:alice)
    alice.update!(email: "alice-new@example.com")
    assert_not alice.verified?
    assert_equal "email_verification_requested", alice.events.last.action
  end

  test "changing password drops other sessions" do
    alice = users(:alice)
    alice.sessions.create!
    alice.update!(password: "another123")
    assert_empty alice.sessions.reload
    assert_equal "password_changed", alice.events.last.action
  end

  test "name rejects links, emails and long text" do
    user = users(:alice)
    assert_not user.update(name: "Claim at prize.com/now")
    assert user.errors[:name].any?
    assert_not user.update(name: "mail me at me@example.com")
    assert_not user.update(name: "a" * 51)
    assert user.update(name: "Alice Q. Owner")
  end

  test "invitation token lets a new user set a password once" do
    user = create_user(email: "invitee@example.com", verified: false)
    token = user.generate_token_for(:invitation)
    assert_equal user, User.find_by_token_for(:invitation, token)

    travel 6.days do
      assert_equal user, User.find_by_token_for(:invitation, token)
    end
    user.update!(password: "newpass123", password_confirmation: "newpass123")
    assert_nil User.find_by_token_for(:invitation, token)
  end

  test "issues_awaiting_answer lists open issues without a real answer" do
    club = create_club(owner: users(:alice), title: "Waiting Club")
    member = add_member(club, users(:bob))
    issue = current_issue_for(club)

    assert_includes users(:bob).issues_awaiting_answer, issue
    create_answer(member, question_for(issue), content: "")
    assert_includes users(:bob).issues_awaiting_answer, issue, "a blank form is not an answer"

    create_answer(member, issue.issue_questions.where.not(id: question_for(issue).id).first)
    assert_not_includes users(:bob).issues_awaiting_answer, issue
  end

  test "issues_awaiting_answer skips paused clubs and pending invitations" do
    paused = create_club(owner: users(:alice), title: "Paused")
    add_member(paused, users(:bob))
    pending = create_club(owner: users(:alice), title: "Pending")
    add_member(pending, users(:bob), active: false)
    paused.update_column(:active, false)

    assert_empty users(:bob).issues_awaiting_answer.where(club: [ paused, pending ])
  end

  test "a user with the UTC default has no known time zone" do
    assert_not User.new(timezone: "UTC").timezone_known?
    assert_not User.new(timezone: nil).timezone_known?
    assert User.new(timezone: "Tokyo").timezone_known?
  end

  test "adopts the browser's time zone once, and never overrides a known one" do
    user = users(:bob)
    user.update!(timezone: "UTC")

    assert user.adopt_browser_timezone("America/Los_Angeles")
    assert_equal "Pacific Time (US & Canada)", user.reload.timezone

    assert_not user.adopt_browser_timezone("Asia/Tokyo")
    assert_equal "Pacific Time (US & Canada)", user.reload.timezone
  end

  test "ignores a browser time zone it can't name" do
    user = users(:bob)
    user.update!(timezone: "UTC")

    assert_not user.adopt_browser_timezone("Not/AZone")
    assert_not user.adopt_browser_timezone("Etc/UTC")
    assert_equal "UTC", user.reload.timezone
  end
end
