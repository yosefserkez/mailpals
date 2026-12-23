require "test_helper"

# One question is enough: the answer form shows the first, the rest fold under
# "More, if you're in the mood".
class AnswerFormFoldTest < ActionDispatch::IntegrationTest
  FOLD = "details[data-answer-fold]"

  setup do
    @club = create_club(owner: users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @questions = @issue.sections_questions_answers(@bob).flat_map { |section| section[:questions].map { |q| q[:question] } }
    @first, @second = @questions
    sign_in_as users(:bob)
  end

  def open_form
    get club_issue_new_reply_path(@club, @issue)
    assert_response :success
  end

  def assert_folded
    assert_select "#{FOLD}:not([open])", count: 1
  end

  def assert_unfolded
    assert_select "#{FOLD}[open]", count: 1
  end

  test "the first question stands alone and every other one is in the fold, in the same form" do
    open_form
    assert_folded
    assert_select "#{FOLD} > summary", text: /More, if you're in the mood/
    assert_select "[data-draft-question]", count: @questions.size
    assert_select "#{FOLD} [data-draft-question]", count: @questions.size - 1
    assert_select "#{FOLD} [data-draft-question='#{@first.id}']", count: 0
    assert_select "form[data-controller='answer-draft'] #{FOLD}", count: 1
    assert_select "#{FOLD} input[type=submit]", count: 0
  end

  test "an answer to the first question leaves it folded" do
    create_answer(@bob, @first)
    create_answer(@bob, @second, content: "")
    open_form
    assert_folded
  end

  test "it opens on a saved answer inside" do
    create_answer(@bob, @second)
    open_form
    assert_unfolded
  end

  test "it opens on a draft inside" do
    AnswerDraft.create!(member: @bob, issue_question: @second, content: "Half a thought")
    open_form
    assert_unfolded
  end

  test "it opens on an error inside" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    file = Rack::Test::UploadedFile.new(StringIO.new("just text"), "text/plain", original_filename: "notes.txt")
    post club_issue_reply_path(@club, @issue), params: { answers: { @first.id => { content: "Hi" }, photo_question.id => { images: [ file ] } } }
    assert_response :unprocessable_entity
    assert_unfolded
    assert_select "#{FOLD} #answer_errors_#{photo_question.id}"
  end

  test "it opens on words typed inside when the save fails elsewhere" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    @issue.update!(sections: %w[photo_wall questions])
    file = Rack::Test::UploadedFile.new(StringIO.new("just text"), "text/plain", original_filename: "notes.txt")
    post club_issue_reply_path(@club, @issue), params: { answers: { photo_question.id => { images: [ file ] }, @first.id => { content: "Keep me" } } }
    assert_response :unprocessable_entity
    assert_unfolded
    assert_select "#{FOLD} textarea", text: "Keep me"
  end

  test "one question in all has no fold" do
    @issue.issue_questions.where.not(id: @first.id).destroy_all
    open_form
    assert_select FOLD, count: 0
    assert_select "[data-draft-question]", count: 1
  end

  test "the answer link's form folds the same way" do
    get answer_link_path(token: AnswerLink.token_for(@bob, @issue))
    assert_folded
  end
end
