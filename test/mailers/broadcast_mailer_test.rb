require "test_helper"

class BroadcastMailerTest < ActionMailer::TestCase
  include MailerAssertions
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

  test "the inbox preview is the post's first words, not its subject" do
    broadcast = Broadcast.create!(subject: "Replies are here", body: "You can now **reply** to an answer.\n\nMore below.", segment: "all")
    message = deliver(BroadcastMailer.with(broadcast: broadcast, user: @user).broadcast)
    assert_match(/\AYou can now reply to an answer\. More below\./, assert_preheader(message))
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
    assert_includes html, ">hi</strong>"
    assert_not_includes html, "<script"
  end

  test "markdown keeps its formatting after premailer inlines the stylesheet" do
    @broadcast.update!(body: "## Heading\n\nFirst paragraph.\n\n- one\n- two")
    BroadcastMailer.with(broadcast: @broadcast, user: @user).broadcast.deliver_now
    doc = Nokogiri::HTML(ActionMailer::Base.deliveries.last.html_part.body.decoded)

    assert_includes doc.at_css("[data-broadcast-body] h2")["style"], "font-size: 20px"
    assert_includes doc.at_css("[data-broadcast-body] ul")["style"], "list-style-type: disc"
    assert_includes doc.at_css("[data-broadcast-body] p")["style"], "margin: 0 0 16px"
  end

  test "test copies get a [TEST] prefix and no broadcast link in the log" do
    BroadcastMailer.with(broadcast: @broadcast, user: @user, test: true).broadcast.deliver_now

    assert_equal "[TEST] News", ActionMailer::Base.deliveries.last.subject
    assert_nil SentEmail.last.broadcast_id
  end
end
