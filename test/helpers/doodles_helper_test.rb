require "test_helper"

class DoodlesHelperTest < ActionView::TestCase
  test "every doodle has its email and push copies" do
    DoodlesHelper::NAMES.each do |name|
      assert Rails.root.join("app/assets/images/doodles/#{name}.png").exist?, "#{name}: run node script/doodle_pngs.js"
      assert Rails.root.join("public/icons/doodles/#{name}.png").exist?, "#{name}: run node script/doodle_pngs.js"
    end
  end

  test "every section and club record has a doodle" do
    Club.sections.each { |section| assert_includes DoodlesHelper::NAMES, section.to_s }
    Scrapbook::RECORDS.each { |_key, doodle, _title| assert_includes DoodlesHelper::NAMES, doodle }
  end

  test "a doodle is an inline SVG that hides from screen readers unless labelled" do
    svg = doodle("crickets", class: "h-12 w-12")
    assert_match(/\A<svg class="doodle h-12 w-12" /, svg)
    assert_includes svg, 'aria-hidden="true"'

    labelled = doodle("crickets", label: "Nobody wrote")
    assert_includes labelled, 'role="img" aria-label="Nobody wrote"'
    assert_not_includes labelled, "aria-hidden"
  end

  test "an unknown doodle fails loudly" do
    assert_raises(ArgumentError) { doodle("nope") }
  end

  test "a section heading is the title with its doodle" do
    heading = section_heading("phone_a_friend")
    assert_includes heading, "Phone a Friend"
    assert_includes heading, 'class="doodle"'
  end
end
