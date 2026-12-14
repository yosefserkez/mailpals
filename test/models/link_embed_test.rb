require "test_helper"

class LinkEmbedTest < ActiveSupport::TestCase
  test "a Spotify track gets the short player, without the tracking parameters" do
    embed = LinkEmbed.for("https://open.spotify.com/track/2Dl1KHm3B5meHmri4xelmb?si=Eiqqu&utm_source=copy-link")

    assert_equal :spotify, embed.provider
    assert_equal "https://open.spotify.com/embed/track/2Dl1KHm3B5meHmri4xelmb", embed.embed_url
    assert_equal 80, embed.height
  end

  test "a Spotify playlist gets the taller player" do
    assert_equal 152, LinkEmbed.for("https://open.spotify.com/intl-de/playlist/37i9dQZF1DXcBWIGoYBM5M").height
  end

  test "YouTube links in each form, with a start time" do
    %w[https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=1m5s https://youtu.be/dQw4w9WgXcQ?t=65
       https://m.youtube.com/watch?v=dQw4w9WgXcQ&t=65s].each do |url|
      embed = LinkEmbed.for(url)

      assert_equal "https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?start=65", embed.embed_url, url
      assert_equal "https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg", embed.thumbnail_url
    end
    assert_equal "https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ", LinkEmbed.for("https://youtube.com/shorts/dQw4w9WgXcQ").embed_url
  end

  test "an Apple Music song takes its name from the URL" do
    embed = LinkEmbed.for("https://music.apple.com/us/album/lose-control-ti%C3%ABsto-remix/1736614799?i=1736614801")

    assert_equal "https://embed.music.apple.com/us/album/lose-control-ti%C3%ABsto-remix/1736614799?i=1736614801", embed.embed_url
    assert_equal 175, embed.height
    assert_equal "Lose Control Tiësto Remix · Apple Music", embed.label
  end

  test "an Apple Podcasts show gets the tall player" do
    embed = LinkEmbed.for("https://podcasts.apple.com/us/podcast/the-daily/id1200361736")

    assert_equal "https://embed.podcasts.apple.com/us/podcast/the-daily/id1200361736", embed.embed_url
    assert_equal 450, embed.height
  end

  test "other links get no player" do
    [ "https://www.nytimes.com/2026/12/13/us/ufo.html", "https://youtube.com/@channel", "https://open.spotify.com/",
      "https://music.apple.com/us/artist/nina-simone/1171", "not a url", "javascript:alert(1)" ].each do |url|
      assert_nil LinkEmbed.for(url), url
    end
  end

  test "labels for links with no player come from LinkLabel, never the query" do
    assert_equal "Ufo pentagon report blumenthal · nytimes.com",
                 LinkEmbed.label("https://www.nytimes.com/2026/12/13/us/ufo-pentagon-report-blumenthal.html?smid=x")
    assert_equal "example.com", LinkEmbed.label("https://example.com/?ref=1")
    assert_equal "Listen on SoundCloud", LinkEmbed.label("https://soundcloud.com/artist/track")
    assert_equal "Listen on Spotify", LinkEmbed.label("https://open.spotify.com/track/2Dl1KHm3B5meHmri4xelmb")
  end
end
