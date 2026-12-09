require "test_helper"

class Admin::UsersControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  admin_emails "admin@example.com"

  setup do
    @admin = create_admin
    sign_in_as @admin
  end

  test "index search matches name, email and username, case-insensitive" do
    by_name = create_user(email: "one@example.com", name: "Alice Smith")
    by_email = create_user(email: "ALIBABA@example.com", name: "Bob")
    by_username = create_user(email: "three@example.com", name: "Carol")
    by_username.update_columns(username: "kalinda")
    other = create_user(email: "dave@example.com", name: "Dave")

    get admin_users_path(q: "ali")

    assert_response :success
    [ by_name, by_email, by_username ].each { |u| assert_select "td", text: u.email }
    assert_select "td", text: other.email, count: 0
  end

  test "show lists memberships, sent emails and audit history" do
    user = create_user(email: "shown@example.com")
    create_club(owner: user, title: "Poetry Circle")
    SentEmail.create!(mailer: "UserMailer", action: "password_reset", to: user.email, subject: "Reset your password", user: user)
    AdminAction.record!(admin: @admin, action: "user.update", target: user)

    get admin_user_path(user)

    assert_response :success
    assert_select "a", text: "Poetry Circle"
    assert_select "td", text: "Reset your password"
    assert_select "td", text: "user.update"
  end

  test "update saves name and email, audits the changes" do
    user = create_user(email: "old@example.com", name: "Old")

    assert_difference -> { AdminAction.where(action: "user.update").count } do
      patch admin_user_path(user), params: { user: { name: "New Name", email: "new@example.com" } }
    end

    assert_redirected_to admin_user_path(user)
    assert_equal "Saved", flash[:notice]
    user.reload
    assert_equal "New Name", user.name
    assert_equal "new@example.com", user.email
    changes = AdminAction.last.details["changes"]
    assert_equal [ "old@example.com", "new@example.com" ], changes["email"]
    assert_equal [ "Old", "New Name" ], changes["name"]
  end

  test "update sets and clears the marketing opt-out" do
    user = create_user

    patch admin_user_path(user), params: { user: { marketing_opted_out: "1" } }
    assert user.reload.marketing_opted_out?

    patch admin_user_path(user), params: { user: { marketing_opted_out: "0" } }
    assert_not user.reload.marketing_opted_out?
  end

  test "update with an invalid email re-renders with errors and writes no audit row" do
    user = create_user(email: "keep@example.com")

    assert_no_difference -> { AdminAction.count } do
      patch admin_user_path(user), params: { user: { email: "not-an-email" } }
    end

    assert_response :unprocessable_entity
    assert_select "li", text: /Email is invalid/
    assert_equal "keep@example.com", user.reload.email
  end

  test "revoke sessions destroys every session, logs signed_out events, audits" do
    user = create_user
    2.times { user.sessions.create! }

    assert_difference -> { user.events.where(action: "signed_out").count }, 2 do
      delete admin_user_sessions_path(user)
    end

    assert_redirected_to admin_user_path(user)
    assert_equal 0, user.sessions.count
    assert AdminAction.exists?(action: "user.sessions.revoke", target: user)
  end

  test "send password reset enqueues the mailer and audits" do
    user = create_user

    assert_enqueued_email_with UserMailer, :password_reset, params: { user: user } do
      post send_password_reset_admin_user_path(user)
    end

    assert_redirected_to admin_user_path(user)
    assert AdminAction.exists?(action: "user.password_reset", target: user)
  end

  test "delete a user with content removes them and snapshots the email in the audit row" do
    owner = create_user
    club = create_club(owner: owner)
    user = create_user(email: "gone@example.com")
    member = add_member(club, user: user)
    issue = club.issues.first
    issue_question = issue.issue_questions.first || issue.issue_questions.create!(prompt: "What did you read?")
    answer = member.answers.create!(issue_question: issue_question, content: "A book")
    answer.comments.create!(member: member, content: "Nice")
    user.sessions.create!

    delete admin_user_path(user)

    assert_redirected_to admin_users_path
    assert_not User.exists?(user.id)
    audit = AdminAction.find_by!(action: "user.delete")
    assert_equal "gone@example.com", audit.details["email"]
  end

  test "delete a user with email history keeps the log rows and nulls their user" do
    user = create_user
    sent = SentEmail.create!(mailer: "UserMailer", action: "password_reset", to: user.email, subject: "Reset", user: user)

    delete admin_user_path(user)

    assert_not User.exists?(user.id)
    assert_nil sent.reload.user_id
  end

  test "delete the sole owner of a club is blocked with an alert naming the club" do
    user = create_user
    create_club(owner: user, title: "Lonely Club")

    delete admin_user_path(user)

    assert_redirected_to admin_user_path(user)
    assert_match "Lonely Club", flash[:alert]
    assert User.exists?(user.id)
  end

  test "admin cannot delete themselves" do
    delete admin_user_path(@admin)

    assert_redirected_to admin_user_path(@admin)
    assert User.exists?(@admin.id)
    assert_not AdminAction.exists?(action: "user.delete")
  end

  test "pagination links stay on this site whatever the query string says" do
    26.times { |i| create_user(email: "page#{i}@example.com") }

    get "/admin/users?host=evil.example&protocol=javascript&q=page"
    assert_response :success
    hrefs = css_select("nav[aria-label=Pagination] a").map { |a| a["href"] }
    assert hrefs.any?
    assert hrefs.all? { |href| href.start_with?("/admin/users?") }, hrefs.inspect
  end
end
