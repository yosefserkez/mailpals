module GuidesHelper
  # The questions on /guides/family-newsletter-questions. All of them come from
  # db/questions.yml, the ones MailPals suggests to clubs (guides_test.rb checks).
  FAMILY_QUESTIONS = {
    "What's new" => [
      "What's a funny or interesting story from your week?",
      "What's the best thing you've eaten this month?",
      "What song have you had on repeat lately?",
      "What's the last photo on your phone that isn't a screenshot? What's the story?",
      "What's something you're looking forward to in the coming months?",
      "What's the kindest thing you've seen someone do lately?",
      "What's the most beautiful thing you've seen this year?"
    ],
    "Childhood and family stories" => [
      "What's your earliest memory?",
      "What's your favorite memory with your family?",
      "What's a family saying or inside joke that only makes sense to you?",
      "What's your favorite memory in your childhood home?",
      "What kind of games did you play as a child?",
      "What did you collect as a kid?",
      "Did your household ever have a cooking disaster, or a meal that turned out really badly one time?",
      "Who's the funniest person in your family?"
    ],
    "Recipes and traditions" => [
      "What's a family tradition you'd like to keep going?",
      "What's a tradition you'd like to start?",
      "What's a meal that reminds you of someone?",
      "Who taught you to cook something, and what was it?",
      "What's the best thing you cook?",
      "What's a smell that takes you straight back to childhood?"
    ],
    "For parents and grandparents" => [
      "What was your first job ever?",
      "What did your first paycheck go toward?",
      "What's the best advice a grandparent gave you?",
      "How did you meet the oldest friend you still talk to?",
      "What was your first concert?",
      "What's a letter or card you've kept for years?",
      "If you could have witnessed one event from your family history, what would it be?"
    ],
    "For kids" => [
      "What's your favorite toy?",
      "If you could have any mythical creature as a pet, which one would you choose?",
      "If your pet could talk, what would it complain about?",
      "What would your dream sandwich have on it?",
      "What would you name a boat?",
      "If you could add one room to your home, what would it be?"
    ],
    "When you want to go deeper" => [
      "What would you title your memoir?",
      "What are you most grateful for in your life right now?",
      "What advice would you give to your teenage self?",
      "What would you put in a time capsule to open in 20 years?",
      "What's a question you'd ask your great-grandparents if you could?",
      "What do you think you'll be nostalgic for in 20 years?"
    ]
  }.freeze
end
