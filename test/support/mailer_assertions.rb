# premailer-rails runs as a delivery interceptor: it inlines CSS into the HTML part and
# generates the text part. Deliver through the :test adapter to see the final message.
module MailerAssertions
  def deliver(mail)
    assert_difference "ActionMailer::Base.deliveries.size", 1 do
      mail.deliver_now
    end
    ActionMailer::Base.deliveries.last
  end

  def assert_premailer_rendered(message)
    assert message.multipart?, "expected multipart mail from premailer"
    assert message.html_part, "expected an HTML part"
    assert message.text_part, "expected a text part"
    assert message.text_part.body.to_s.strip.present?
    assert_equal [ "mail@mail.mailpals.net" ], message.from

    html = Nokogiri::HTML(message.html_part.body.to_s)
    assert_empty html.css("link[rel=stylesheet]"), "premailer should replace stylesheet links"
    assert_preheader(message, html)
    html
  end

  # Every member email sets the line inboxes show after the subject, and it says something
  # the subject doesn't: without one, inboxes show the masthead, which repeats it.
  def assert_preheader(message, html = Nokogiri::HTML(message.html_part.body.to_s))
    node = html.at_css("body > div[style*='display: none']")
    assert node, "expected a preheader (content_for :preheader)"
    text = node.text.gsub(/[\u034F\u200C\u00A0\s]+/, " ").strip
    assert text.present?, "expected preheader text"
    refute_includes text.downcase, message.subject.to_s.downcase, "the preheader repeats the subject"
    text
  end

  # A Tailwind utility class on this element should arrive as an inline style.
  def assert_inlined(html, selector, property)
    node = html.at_css(selector)
    assert node, "expected #{selector} in mail HTML"
    assert_includes node["style"].to_s, property, "expected inlined #{property} on #{selector}"
  end

  # The HTML and text parts both carry a working leave-club link for this member.
  def assert_unsubscribe_link(message, member)
    link = Nokogiri::HTML(message.html_part.body.to_s).at_css("a[href*='/unsubscribe/']")
    assert link, "expected an unsubscribe link in the HTML part"
    url = link["href"]
    token = URI(url).path.delete_prefix("/unsubscribe/")
    assert_equal member, Member.find_by_token_for(:club_unsubscribe, token), "expected a token for #{member.email}"
    assert_includes message.text_part.body.to_s, url, "expected the unsubscribe link in the text part"
  end
end
