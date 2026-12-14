require "application_system_test_case"

class LinkCardTest < ApplicationSystemTestCase
  # A video in an answer is a card until tapped: no player loads with the page.
  test "tapping a video card swaps it for the player" do
    club = create_club(owner: users(:alice))
    add_member(club, users(:bob))
    issue = current_issue_for(club)
    create_answer(club.membership(users(:alice)), question_for(issue), content: "Watch this\nhttps://youtu.be/dQw4w9WgXcQ")
    issue.update_column(:sent_at, 1.hour.ago)

    visit sign_in_path
    fill_in "Email", with: users(:bob).email
    fill_in "Password", with: "password123"
    click_button "Sign in"
    assert_no_current_path sign_in_path

    visit club_issue_path(club, issue)
    assert_no_selector "iframe"

    find("[data-link-card]").click

    assert_selector "iframe[src='https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?autoplay=1']"
    assert_no_selector "[data-link-card]"
    assert_equal 1, page.driver.browser.window_handles.size, "the tap plays in place, no new tab"
  end
end
