require "test_helper"

class BroadcastMailerTest < ActionMailer::TestCase
  setup do
    @user = create_user
    @broadcast = Broadcast.create!(subject: "News", body: "<script>alert(1)</script>**hi**", segment: "all")
  end

  test "Resend receives one-click unsubscribe headers and the body links to unsubscribe" do
    mail = BroadcastMailer.with(broadcast: @broadcast, user: @user).broadcast.message
    params = ActionMailer::Base.delivery_methods.fetch(:resend).new({}).build_resend_params(mail)
    url = Rails.application.routes.url_helpers.marketing_unsubscribe_url(
      @user.generate_token_for(:marketing_unsubscribe), **ActionMailer::Base.default_url_options
    )

    assert_equal "<#{url}>", params[:headers]["List-Unsubscribe"]
    assert_equal "List-Unsubscribe=One-Click", params[:headers]["List-Unsubscribe-Post"]
    assert_not params[:headers].keys.any? { |k| k.to_s.start_with?("X-Mailpals") }
    assert_includes params[:html], url
    assert_includes params[:text], url
  end

  test "replies go to hi@mailpals.net" do
    mail = BroadcastMailer.with(broadcast: @broadcast, user: @user).broadcast.message
    params = ActionMailer::Base.delivery_methods.fetch(:resend).new({}).build_resend_params(mail)

    assert_equal [ "hi@mailpals.net" ], mail.reply_to
    assert_includes Array(params[:reply_to]).join, "hi@mailpals.net"
  end

  test "markdown body is rendered and sanitized" do
    mail = BroadcastMailer.with(broadcast: @broadcast, user: @user).broadcast

    html = mail.html_part.body.decoded
    assert_includes html, "<strong>hi</strong>"
    assert_not_includes html, "<script"
  end

  test "test copies get a [TEST] prefix and no broadcast link in the log" do
    BroadcastMailer.with(broadcast: @broadcast, user: @user, test: true).broadcast.deliver_now

    assert_equal "[TEST] News", ActionMailer::Base.deliveries.last.subject
    assert_nil SentEmail.last.broadcast_id
  end
end
