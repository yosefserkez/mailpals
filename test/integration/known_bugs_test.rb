require "test_helper"

# Pages that used to be broken, kept as smoke tests so they stay fixed.
class KnownBugsTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @club = create_club(owner: @alice)
    @issue = current_issue_for(@club)
    sign_in_as @alice
  end

  # The questions list rendered a partial that didn't exist. Questions are edited on the
  # issue's edit page, so the list sends you there.
  test "issue questions index leads to the issue's edit page" do
    get club_issue_issue_questions_path(@club, @issue)
    assert_redirected_to edit_club_issue_path(@club, @issue)
  end
end
