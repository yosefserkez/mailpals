require "test_helper"

class ThemesTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @club = create_club(owner: @alice)
    @issue = current_issue_for(@club)
    sign_in_as @alice
  end

  Club::THEMES.each do |theme|
    test "club pages render with the #{theme} theme" do
      @club.update!(theme: theme)
      assert_theme_renders(theme)
    end
  end

  # blocky.css ships in app/assets/stylesheets/themes but is not in Club::THEMES, so a
  # club can't select it through validations. Render it anyway so the stylesheet stays covered.
  test "club pages render with the blocky theme" do
    @club.update_column(:theme, "blocky")
    assert_theme_renders("blocky")
  end

  private

  def assert_theme_renders(theme)
    get club_issues_path(@club)
    assert_response :success
    assert_select "body.theme--#{theme}"
    assert_select "link[rel=stylesheet][href*='themes/#{theme}']"

    get club_issue_path(@club, @issue)
    assert_response :success
    assert_select "div.theme--#{theme} h1", @club.title
  end
end
