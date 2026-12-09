require "test_helper"

# Pins pages that are broken today, so the upgrade doesn't hide a change in behavior.
# When one of these is fixed, replace the assertion with a real smoke test.
class KnownBugsTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @club = create_club(owner: @alice)
    @issue = current_issue_for(@club)
    sign_in_as @alice
  end

  # Questions are routed under clubs, but questions/index.html.erb calls the
  # non-nested `new_question_path`, which doesn't exist.
  # Only the platform admin can open the question bank.
  test "questions index raises on a missing route helper" do
    sign_in_as create_user(email: "yosefserkez@gmail.com")
    error = assert_raises(ActionView::Template::Error) { get club_questions_path(@club) }
    assert_match "new_question_path", error.message
  end

  # issue_questions/index.html.erb renders a `sections_form` partial that doesn't exist.
  test "issue questions index raises on a missing partial" do
    error = assert_raises(ActionView::Template::Error) { get club_issue_issue_questions_path(@club, @issue) }
    assert_match "sections_form", error.message
  end
end
