require "test_helper"

class SharesTest < ActionDispatch::IntegrationTest
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @member = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @text_question = question_for(@issue)
    @photo_question = @issue.issue_questions.find_by(kind: "image") || flunk("expected a photo question")
  end

  def png
    Rack::Test::UploadedFile.new(StringIO.new(PNG_BYTES), "image/png", true, original_filename: "porch.png")
  end

  test "a signed-out share goes to sign in" do
    post share_path, params: { text: "Hello" }
    assert_redirected_to sign_in_path
  end

  test "shared text lands in a text answer I pick" do
    sign_in_as users(:bob)
    post share_path, params: { title: "Look", text: "A great article", url: "https://example.com/a" }
    assert_redirected_to share_path
    follow_redirect!
    assert_select "#share", text: /A great article/
    assert_select "##{ActionView::RecordIdentifier.dom_id(@issue, :share)} form[action=?]", share_path

    patch share_path, params: { issue_question_id: @text_question.id }
    assert_redirected_to club_issue_edit_reply_path(@club, @issue)
    answer = Answer.find_by(member: @member, issue_question: @text_question)
    assert_equal "Look\nA great article\nhttps://example.com/a", answer.content
    assert @issue.answered_by?(@member)
  end

  test "shared text adds to an answer I already wrote" do
    create_answer(@member, @text_question, content: "My start")
    sign_in_as users(:bob)
    post share_path, params: { text: "More" }
    patch share_path, params: { issue_question_id: @text_question.id }
    assert_equal "My start\n\nMore", Answer.find_by(member: @member, issue_question: @text_question).content
  end

  test "shared photos attach to a photo question only" do
    sign_in_as users(:bob)
    post share_path, params: { images: [ png ] }
    follow_redirect!
    assert_select "#share img[alt='porch.png']"

    patch share_path, params: { issue_question_id: @text_question.id }
    assert_redirected_to share_path
    assert_nil Answer.find_by(member: @member, issue_question: @text_question)

    patch share_path, params: { issue_question_id: @photo_question.id }
    assert_redirected_to club_issue_edit_reply_path(@club, @issue)
    assert_equal 1, Answer.find_by(member: @member, issue_question: @photo_question).images.count
  end

  test "I can't share into a club I'm not in" do
    other = create_club(owner: users(:alice), title: "Secret Club")
    sign_in_as users(:bob)
    post share_path, params: { text: "Sneaky" }
    patch share_path, params: { issue_question_id: question_for(current_issue_for(other)).id }
    assert_equal 0, Answer.where(issue_question: question_for(current_issue_for(other))).count
  end

  test "discard drops the staged photos" do
    sign_in_as users(:bob)
    post share_path, params: { images: [ png ] }
    assert_enqueued_jobs 1, only: ActiveStorage::PurgeJob do
      delete share_path
    end
    assert_redirected_to clubs_path
    get share_path
    assert_select "#share", text: /Nothing to share right now/
  end

  test "an empty share says what to do" do
    sign_in_as users(:bob)
    post share_path, params: { text: "  " }
    assert_redirected_to share_path
    assert_equal "I couldn't use that. Share a photo or some text.", flash[:alert]
  end
end
