require "test_helper"

class TextFormattingHelperTest < ActiveSupport::TestCase
  def format_and_sanitize_text(text, media: nil)
    ApplicationController.render(inline: "<%= format_and_sanitize_text(text, media: media) %>", locals: { text: text, media: media })
  end

  TEXT = "My pick:\nhttps://open.spotify.com/track/2Dl1KHm3B5meHmri4xelmb?si=x\n" \
         "https://youtu.be/dQw4w9WgXcQ\nAll different, see https://example.com/a/b?c=d"

  test "on the web a player link alone on its line becomes the player" do
    html = format_and_sanitize_text(TEXT, media: :web)

    assert_includes html, %(<iframe src="https://open.spotify.com/embed/track/2Dl1KHm3B5meHmri4xelmb")
    assert_includes html, %(src="https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ")
    assert_includes html, ">Listen on Spotify</a>"
    assert_includes html, %(<a class="link" href="https://example.com/a/b?c=d">example.com/a/b</a>)
    assert_includes html, "<p>My pick:</p>"
  end

  test "a player link inside a sentence stays a labelled link" do
    html = format_and_sanitize_text("Hear https://open.spotify.com/track/2Dl1KHm3B5meHmri4xelmb now", media: :web)

    assert_not_includes html, "<iframe"
    assert_includes html, ">Listen on Spotify</a>"
  end

  test "email shows the YouTube thumbnail and labels the rest, with no players" do
    html = format_and_sanitize_text(TEXT, media: :email)

    assert_not_includes html, "<iframe"
    assert_includes html, %(src="https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg")
    assert_includes html, ">Listen on Spotify</a>"
    assert_not_includes html, "si=x</a>"
  end

  test "replies get labels and no players" do
    html = format_and_sanitize_text(TEXT)

    assert_not_includes html, "<iframe"
    assert_not_includes html, "<img"
    assert_includes html, ">Watch on YouTube</a>"
  end

  test "member text is still sanitized around players" do
    html = format_and_sanitize_text("<script>alert(1)</script>\nhttps://youtu.be/dQw4w9WgXcQ", media: :web)

    assert_not_includes html, "<script"
  end
end
