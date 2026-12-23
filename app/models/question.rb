class Question < ApplicationRecord
    SUGGESTIONS = Rails.root.join("db/questions.yml")

    validates :prompt, presence: true
    validates :category, presence: true

    # db/questions.yml: category => prompts.
    def self.suggestions = YAML.load_file(SUGGESTIONS)

    # Adds the questions in db/questions.yml that the database doesn't have yet. Edited or removed ones stay as they are.
    def self.add_new_suggestions(path = SUGGESTIONS)
      known = pluck(:prompt).to_set
      YAML.load_file(path).flat_map do |category, prompts|
        prompts.reject { |prompt| known.include?(prompt) }.map { |prompt| create!(prompt:, category:, asked_by: "MailPals") }
      end
    end
end
