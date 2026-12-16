module PagesHelper
  # The front page's questions and answers. One list, so the page and the copy search
  # engines read (faq_structured_data) always match.
  def landing_faqs
    [
      [ "Does everyone need an account or an app?",
        "Nobody needs an app. The people you invite set a password once, to accept. After that, the link in each question email opens the answer form without signing in. If you like, add MailPals to your phone's home screen for gentle nudges. It's the website, installed: no app store." ],
      [ "Who picks the questions?",
        "MailPals suggests a few for each issue, from what happened this week to life stories and big ideas. Whoever runs the club can keep them, swap them or write their own." ],
      [ "How often does it go out?",
        "You choose: every week, every two weeks, every month, or less. Each issue goes out on the day and time you pick, in your time zone." ],
      [ "What does it cost?",
        "Nothing. MailPals is free." ],
      [ "How do I reply to someone's answer?",
        "Leave a reply under it on the issue page. Or better, call them. Starting conversations is the whole point." ]
    ]
  end
end
