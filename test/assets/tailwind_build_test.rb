require "test_helper"

# `bin/rails test` runs test:prepare, which tailwindcss-rails extends with tailwindcss:build.
# This test checks the build output instead of rebuilding, so parallel workers never read
# a half-written file.
class TailwindBuildTest < ActiveSupport::TestCase
  BUILD = Rails.root.join("app/assets/builds/tailwind.css")

  setup do
    assert BUILD.exist?, "run bin/rails tailwindcss:build first"
    @css = BUILD.read
  end

  test "includes utility classes used in views" do
    [
      ".max-w-2xl",
      ".space-y-6",
      ".bg-amber-50",
      'md\:grid-cols-2',
      '.text-\[var\(--secondary-color\)\]'
    ].each do |selector|
      assert_includes @css, selector
    end
  end

  test "includes the typography plugin" do
    assert_includes @css, ".prose"
  end

  test "applies the custom mailpals-green color to submit buttons" do
    # Tailwind 3 emits rgb(9 139 64 / ...); newer versions may emit the hex value.
    assert_match(/rgb\(9 139 64|#098b40/i, @css)
  end
end
