require "test_helper"

class AnswerLinksTest < ActionDispatch::IntegrationTest
  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
    @token = AnswerLink.token_for(@bob, @issue)
  end

  test "a signed-out member opens the form from the link and nothing is written" do
    assert_no_difference -> { Answer.count } do
      get answer_link_path(token: @token)
    end

    assert_response :success
    assert_select "form[action=?][method=post]", answer_link_path(token: @token)
    assert_match @question.prompt, response.body
    assert_equal 1, AnalyticsEvent.where(name: "answer_link_opened", member_id: @bob.id, issue_id: @issue.id).count
  end

  test "a signed-out member saves answers from the link" do
    post answer_link_path(token: @token), params: { answers: { @question.id => { content: "Great week" } } }

    assert_redirected_to answer_link_path(token: @token)
    assert_equal "Answers saved.", flash[:notice]
    assert_equal "Great week", @question.answers.find_by(member: @bob).content
    assert_equal 1, AnalyticsEvent.where(name: "answer_link_saved", member_id: @bob.id).count
  end

  test "an app user's link with a handoff token lands on the form and counts one open" do
    handoff = users(:bob).generate_token_for(:app_handoff)
    get answer_link_path(token: @token, h: handoff)
    assert_redirected_to answer_link_path(token: @token)

    follow_redirect!
    assert_response :success
    assert_select "#app-handoff-banner[data-app-handoff-path-value=?]", answer_link_path(token: @token)
    assert_select "form[data-answer-draft-key-value=?]", "mailpals:answer-draft:#{users(:bob).id}:#{@issue.id}"
    assert_equal 1, AnalyticsEvent.where(name: "answer_link_opened").count
  end

  test "the page after a save does not count as another open" do
    post answer_link_path(token: @token), params: { answers: { @question.id => { content: "Great week" } } }
    follow_redirect!

    assert_response :success
    assert_equal 0, AnalyticsEvent.where(name: "answer_link_opened").count
    assert_equal 1, AnalyticsEvent.where(name: "answer_link_saved").count
  end

  test "a member who already answered sees their saved answer" do
    create_answer(@bob, @question, content: "Already said this")
    get answer_link_path(token: @token)
    assert_match "Already said this", response.body
  end

  test "a link for a sent issue shows the dead-link page" do
    @issue.update_column(:sent_at, Time.current)

    get answer_link_path(token: @token)

    assert_response :unprocessable_entity
    assert_match "already went out", response.body
    assert_select "a[href=?]", sign_in_path
    assert_equal 1, AnalyticsEvent.where(name: "answer_link_dead").count
  end

  test "a tampered link shows the dead-link page" do
    get answer_link_path(token: "nope")
    assert_response :unprocessable_entity
  end

  test "a dead link can't save answers" do
    @issue.update_column(:sent_at, Time.current)
    assert_no_difference -> { Answer.count } do
      post answer_link_path(token: @token), params: { answers: { @question.id => { content: "Late" } } }
    end
    assert_response :unprocessable_entity
  end

  test "a crafted body can't save answers onto another club's issue" do
    other_question = question_for(current_issue_for(create_club(owner: users(:carol))))

    post answer_link_path(token: @token),
      params: { answers: { @question.id => { content: "Mine", issue_question_id: other_question.id } } }

    assert_equal "Mine", @question.answers.find_by(member: @bob).content
    assert_empty other_question.answers
  end

  test "an image answer attaches to the link member's answer" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    png = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)
    image = Rack::Test::UploadedFile.new(StringIO.new(png), "image/png", original_filename: "photo.png")

    post answer_link_path(token: @token), params: { answers: { photo_question.id => { images: [ image ] } } }

    assert photo_question.answers.find_by(member: @bob).images.attached?
  end

  test "a signed-out visit to the reply page records the sign-in wall" do
    get club_issue_new_reply_path(@club, @issue)

    assert_redirected_to sign_in_path
    assert_equal 1, AnalyticsEvent.where(name: "answer_sign_in_wall", issue_id: @issue.id).count
  end

  test "signed-in reply still saves and a crafted body stays on its own issue" do
    other_question = question_for(current_issue_for(create_club(owner: users(:carol))))
    sign_in_as users(:bob)

    post club_issue_reply_path(@club, @issue),
      params: { answers: { @question.id => { content: "Signed in", issue_question_id: other_question.id } } }

    assert_redirected_to club_issues_url(@club)
    assert_equal "Signed in", @question.answers.find_by(member: @bob).content
    assert_empty other_question.answers
  end
end
