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
      ".bg-sheet",
      ".text-muted",
      ".font-serif"
    ].each do |selector|
      assert_includes @css, selector
    end
  end

  test "includes the typography plugin" do
    assert_includes @css, ".prose"
  end

  test "colours come from the design tokens, light and dark" do
    assert_includes @css, "--ink:"
    assert_includes @css, "prefers-color-scheme:dark"
  end

  test "the email stylesheet stays small and carries no Tailwind variables" do
    mailer = Rails.root.join("lib/assets/builds/mailer.css")
    assert mailer.exist?, "run bin/rails tailwindcss:build first"
    css = mailer.read
    # Premailer copies matching rules onto every element. Tailwind's --tw-* variables
    # made a newsletter 136 KB, past Gmail's 102 KB clip (DESIGN.md, "Email").
    assert_not_includes css, "--tw-"
    assert_operator css.bytesize, :<, 10_000
  end
end
