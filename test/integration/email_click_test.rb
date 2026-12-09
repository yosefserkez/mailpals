require "test_helper"

class EmailClickTest < ActionDispatch::IntegrationTest
  test "email links carry one click token that the log entry stores" do
    UserMailer.with(user: create_user).password_reset.deliver_now

    mail = ActionMailer::Base.deliveries.last
    tokens = mail.html_part.body.decoded.scan(/[?&;]e=([1-9A-Za-z]+)/).flatten.uniq
    assert_equal 1, tokens.size
    assert_equal tokens.first, SentEmail.last.click_token
  end

  test "a click is recorded and the token leaves the address bar" do
    email = SentEmail.create!(mailer: "IssueMailer", to: "a@example.com", click_token: "tok123", created_at: 5.minutes.ago)

    get "/?e=tok123&ref=x"

    assert_redirected_to "/?ref=x"
    assert email.reload.clicked_at.present?
  end

  test "a click on a handoff link redirects once and drops both tokens" do
    SentEmail.create!(mailer: "IssueMailer", to: "a@example.com", click_token: "tok123", created_at: 5.minutes.ago)

    get "/?e=tok123&h=handoff"

    assert_redirected_to "/"
  end
end
