require "test_helper"

class NudgesTest < ActionDispatch::IntegrationTest
  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @member = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @cards = UpNext.new(users(:bob)).cards.map(&:question)
    @question = @cards.third
    @nudge = Nudge.create!(user: users(:bob), member: @member, issue_question: @question, sent_at: 1.hour.ago)
  end

  test "a nudge opens home on its question, with the field ready" do
    sign_in_as users(:bob)
    get clubs_path(question: @question.id)
    assert_select "#up-next[data-up-next-focus-value=true]"
    assert_select "#up-next [data-deck-place=top] input[name=question_id][value=?]", @question.id.to_s
    following = @cards.drop(@cards.index(@question) + 1)
    assert_select "#up-next [data-deck-card]:nth-child(2) input[name=question_id][value=?]", following.first.id.to_s
  end

  test "a question the member can't answer here is ignored" do
    other = question_for(current_issue_for(create_club(owner: users(:carol), title: "Other")))
    sign_in_as users(:bob)
    get clubs_path(question: other.id)
    assert_select "#up-next [data-deck-place=top] input[name=question_id][value=?]", @cards.first.id.to_s
  end

  test "a tap counts the nudge as opened once, cleans the URL, and counts the answer it leads to" do
    sign_in_as users(:bob)
    get clubs_path(question: @question.id, push: "answer", n: @nudge.id)
    assert_redirected_to clubs_path(question: @question.id)
    assert_not_nil @nudge.reload.opened_at
    opened_at = @nudge.opened_at

    get clubs_path(question: @question.id, push: "answer", n: @nudge.id)
    assert_equal opened_at, @nudge.reload.opened_at
    assert_equal 2, AnalyticsEvent.where(name: "push_nudge_opened", issue_id: @issue.id).count

    post up_next_path, params: { question_id: @question.id, answers: { @question.id => { content: "From the nudge" } } }
    assert_equal 1, AnalyticsEvent.where(name: "push_answer_saved", member_id: @member.id, issue_id: @issue.id).count
  end

  test "someone else's nudge isn't marked opened" do
    sign_in_as users(:alice)
    get clubs_path(question: @question.id, push: "answer", n: @nudge.id)
    assert_nil @nudge.reload.opened_at
  end

  test "Not this one turns the question down with the signed token, no sign-in, once" do
    token = @nudge.generate_token_for(:decline)
    post decline_nudge_path(token: token)
    assert_response :no_content
    assert_not_nil @nudge.reload.declined_at
    assert_equal 1, AnalyticsEvent.where(name: "push_nudge_declined", member_id: @member.id).count

    post decline_nudge_path(token: token)
    assert_response :not_found
  end

  test "a bad token turns nothing down, and a GET does nothing" do
    post decline_nudge_path(token: "nope")
    assert_response :not_found
    assert_raises(ActionController::RoutingError) do
      Rails.application.routes.recognize_path(decline_nudge_path(token: "x"), method: :get)
    end
  end
end
