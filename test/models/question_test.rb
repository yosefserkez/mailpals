require "test_helper"

class QuestionTest < ActiveSupport::TestCase
  test "adds only the suggestions the database doesn't have" do
    file = Tempfile.new([ "questions", ".yml" ])
    file.write({ "weekly" => [ questions(:highlight).prompt, "What made you laugh?" ], "fun" => [ "Mountains, beach or city?" ] }.to_yaml)
    file.close

    added = assert_difference("Question.count", 2) { Question.add_new_suggestions(file.path) }
    assert_equal [ [ "What made you laugh?", "weekly" ], [ "Mountains, beach or city?", "fun" ] ], added.map { [ it.prompt, it.category ] }

    assert_no_difference("Question.count") { Question.add_new_suggestions(file.path) }
  ensure
    file&.unlink
  end

  test "every suggestion is unique and has a category" do
    suggestions = YAML.load_file(Question::SUGGESTIONS)
    prompts = suggestions.values.flatten

    assert_equal prompts.uniq.size, prompts.size
    assert suggestions.keys.all?(&:present?)
    assert prompts.all? { it.is_a?(String) && it.strip.present? }
  end
end
