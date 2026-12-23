require "test_helper"

class QuestionPackTest < ActiveSupport::TestCase
  SUGGESTIONS = YAML.load_file(Question::SUGGESTIONS).values.flatten.freeze

  test "every pack question is one MailPals suggests, word for word" do
    QuestionPack.all.each { |pack| assert_empty pack.prompts - SUGGESTIONS, pack.slug }
  end

  test "a pack has as many different questions as its title says, in a few groups" do
    QuestionPack.all.each do |pack|
      assert_equal pack.title[/\d+/].to_i, pack.prompts.uniq.size, pack.slug
      assert_equal pack.prompts.size, pack.prompts.uniq.size, pack.slug
      assert_includes 35..50, pack.prompts.size
      assert_includes 4..6, pack.groups.size
    end
  end

  test "packs hardly repeat each other" do
    QuestionPack.all.combination(2) do |one, other|
      assert_operator (one.prompts & other.prompts).size, :<=, 3, "#{one.slug} and #{other.slug}"
    end
  end

  test "the family pack is the family guide, not a second page" do
    family = QuestionPack["family"]
    assert_equal Guide.find("family-newsletter-questions").title, family.title
    assert_not_includes QuestionPack.published, family
    assert_equal %w[grandparents long-distance-friends teams], QuestionPack.published.map(&:slug)
    assert_raises(ActiveRecord::RecordNotFound) { QuestionPack.find("family") }
  end

  test "an unknown slug is no pack" do
    [ nil, "", "nope", [ "teams" ], { "teams" => "1" } ].each { |slug| assert_nil QuestionPack[slug] }
  end

  test "draw skips questions already asked and keeps their category" do
    pack = QuestionPack["teams"]
    left = pack.prompts.last(2)
    drawn = pack.draw(4, except: pack.prompts - left)
    assert_equal left.sort, drawn.pluck(:prompt).sort
    drawn.each { |question| assert_includes Question.suggestions.fetch(question[:category]), question[:prompt] }
  end

  test "a new club's two issues draw from the pack, without the questions table and without repeats" do
    Question.delete_all
    10.times do
      club = create_club(question_pack: QuestionPack["grandparents"], default_number_questions: 4)
      prompts = club.issues.flat_map { |issue| issue.questions.pluck(:prompt) }
      assert_equal 8, prompts.uniq.size
      assert_empty prompts - QuestionPack["grandparents"].prompts
    end
  end

  test "a club without a pack draws from the questions table" do
    prompts = create_club.issues.flat_map { |issue| issue.questions.pluck(:prompt) }
    assert_empty prompts - Question.pluck(:prompt)
  end
end
