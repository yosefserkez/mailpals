require "test_helper"

class SentEmailObserverTest < ActionMailer::TestCase
  test "password reset delivery is logged with mailer, action, recipient and user" do
    user = create_user(email: "reset@example.com")

    assert_difference -> { SentEmail.count }, 1 do
      UserMailer.with(user: user).password_reset.deliver_now
    end

    row = SentEmail.last
    assert_equal "UserMailer", row.mailer
    assert_equal "password_reset", row.action
    assert_equal "reset@example.com", row.to
    assert_equal "Reset your password", row.subject
    assert_equal user.id, row.user_id
    assert_nil row.broadcast_id
    assert_equal ActionMailer::Base.deliveries.last.message_id, row.message_id
  end

  test "issue delivery records the member's user" do
    member_user = create_user
    club = create_club
    member = add_member(club, member_user)
    issue = club.issues.first

    IssueMailer.deliver_issue(member, issue).deliver_now

    row = SentEmail.last
    assert_equal "IssueMailer", row.mailer
    assert_equal "deliver_issue", row.action
    assert_equal member_user.id, row.user_id
  end

  test "the provider that sent the email is recorded" do
    message = UserMailer.with(user: create_user).password_reset.message
    message[MailProviders::FailoverDelivery::PROVIDER_HEADER] = "mailjet"
    message.message_id = "1152921547879287282"

    SentEmailObserver.delivered_email(message)

    assert_equal [ "mailjet", "1152921547879287282" ], SentEmail.last.values_at(:provider, :message_id)
  end

  test "an observer error does not break delivery" do
    user = create_user

    stub_method(SentEmail, :create!, ->(*) { raise "logging is down" }) do
      assert_nothing_raised { UserMailer.with(user: user).password_reset.deliver_now }
    end

    assert_equal [ user.email ], ActionMailer::Base.deliveries.last.to
  end

  test "internal headers are not forwarded to Resend" do
    mail = UserMailer.with(user: create_user).password_reset.message
    params = ActionMailer::Base.delivery_methods.fetch(:resend).new({}).build_resend_params(mail)

    assert_nil params[:headers]
    assert_equal "UserMailer", mail["X-Mailpals-Mailer"].value
  end
end
