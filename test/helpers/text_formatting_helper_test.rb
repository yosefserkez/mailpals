require "test_helper"

class TextFormattingHelperTest < ActiveSupport::TestCase
  def format_and_sanitize_text(text, media: nil)
    ApplicationController.render(inline: "<%= format_and_sanitize_text(text, media: media) %>", locals: { text: text, media: media })
  end

  TEXT = "My pick:\nhttps://open.spotify.com/track/2Dl1KHm3B5meHmri4xelmb?si=x\n" \
         "https://youtu.be/dQw4w9WgXcQ\nAll different, see https://example.com/a/b?c=d\nhttps://example.com/a/b?c=d"

  test "on the web a player link alone on its line becomes the player" do
    html = format_and_sanitize_text(TEXT, media: :web)

    assert_includes html, %(<iframe src="https://open.spotify.com/embed/track/2Dl1KHm3B5meHmri4xelmb")
    assert_includes html, %(data-link-card-src-value="https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?autoplay=1")
    assert_includes html, %(src="https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg"), "a video is a card until tapped"
    assert_equal 1, html.scan("<iframe").size, "only Spotify's one-line player loads up front"
    assert_includes html, ">Listen on Spotify</a>"
    assert_includes html, %(<a class="link" href="https://example.com/a/b?c=d">example.com</a>)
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
    assert_includes html, %(src="https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg")
    assert_includes html, ">Listen on Spotify</a>"
    assert_not_includes html, "si=x</a>"
  end

  test "replies get labels and no players" do
    html = format_and_sanitize_text(TEXT)

    assert_not_includes html, "<iframe"
    assert_not_includes html, "<img"
    assert_includes html, ">Watch on YouTube</a>"
  end

  test "on the web a fetched link alone on its line becomes a card" do
    LinkPreview.create!(url: "https://example.com/a/b?c=d", status: "ready", title: "A <b>page</b>",
                        site_name: "Example", image_url: "https://example.com/card.jpg")
    html = format_and_sanitize_text(TEXT, media: :web)

    assert_includes html, "data-link-card"
    assert_includes html, "A &lt;b&gt;page&lt;/b&gt;"
    assert_includes html, %(referrerpolicy="no-referrer")
    assert_includes html, ">example.com</a>", "a link inside a sentence stays a label"
  end

  test "email shows a fetched preview as a card, players included" do
    url = "https://open.spotify.com/track/2Dl1KHm3B5meHmri4xelmb?si=x"
    LinkPreview.create!(url: url, status: "ready", title: "Sinnerman", description: "Nina Simone", site_name: "Spotify",
                        image_url: "https://i.scdn.co/image/cover.jpg")
    html = format_and_sanitize_text(TEXT, media: :email)

    assert_includes html, ">Sinnerman</a>"
    assert_includes html, %(src="https://i.scdn.co/image/cover.jpg")
    assert_includes html, "Nina Simone"
    assert_not_includes html, "<iframe"
  end

  test "email shows a video as a small card, even before its preview" do
    LinkPreview.create!(url: "https://youtu.be/dQw4w9WgXcQ", status: "failed")
    html = format_and_sanitize_text(TEXT, media: :email)

    assert_includes html, %(src="https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg")
    assert_includes html, %(width="128" height="72")
    assert_includes html, "Watch on YouTube ›"
  end

  test "an Apple album is a card from its preview, not a tall player" do
    url = "https://music.apple.com/us/album/pastel-blues/1440873441"
    LinkPreview.create!(url: url, status: "ready", title: "Pastel Blues by Nina Simone", site_name: "Apple Music")
    html = format_and_sanitize_text(url, media: :web)

    assert_not_includes html, "<iframe"
    assert_includes html, "data-link-card"
  end

  test "member text is still sanitized around players" do
    html = format_and_sanitize_text("<script>alert(1)</script>\nhttps://youtu.be/dQw4w9WgXcQ", media: :web)

    assert_not_includes html, "<script"
  end
end
