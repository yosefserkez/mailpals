require "test_helper"

class LinkPreview::FetcherTest < ActiveSupport::TestCase
  def fetch(url, body)
    fetcher = LinkPreview::Fetcher.new(url)
    stub_method(fetcher, :get, ->(*, **) { body }) { fetcher.call }
  end

  test "reads Open Graph tags" do
    html = <<~HTML
      <html><head><title>Fallback</title>
      <meta property="og:title" content="Sinnerman">
      <meta property="og:description" content="Nina Simone · Pastel Blues · Song · 1965">
      <meta property="og:site_name" content="Spotify">
      <meta property="og:image" content="https://i.scdn.co/image/cover.jpg">
      </head></html>
    HTML
    result = fetch("https://open.spotify.com/track/2Dl1KHm3B5meHmri4xelmb", html)

    assert_equal "Sinnerman", result.title
    assert_equal "Nina Simone · Pastel Blues · Song · 1965", result.description
    assert_equal "Spotify", result.site_name
    assert_equal "https://i.scdn.co/image/cover.jpg", result.image_url
  end

  test "falls back to the title tag and makes a relative picture absolute" do
    html = %(<html><head><title> A   plain &amp; page </title><meta name="twitter:image" content="/img/card.png"></head></html>)
    result = fetch("https://example.com/post/1", html)

    assert_equal "A plain & page", result.title
    assert_equal "https://example.com/img/card.png", result.image_url
  end

  test "trims Apple's own suffixes" do
    html = %(<meta property="og:title" content="Days Like This by Anderson .Paak on\u00a0Apple\u00a0Music"><meta property="og:image" content="https://is1-ssl.mzstatic.com/image/thumb/Music211/v4/2b/x.jpg/1200x630wp-60.jpg"><meta property="og:site_name" content="Apple Music - Web Player">)
    result = fetch("https://music.apple.com/us/album/days-like-this/6801692287?i=6801692310", html)

    assert_equal "Days Like This by Anderson .Paak", result.title
    assert_equal "Apple Music", result.site_name
    assert_equal "https://is1-ssl.mzstatic.com/image/thumb/Music211/v4/2b/x.jpg/600x600bb.jpg", result.image_url
  end

  test "a sign-in or bot-check page is not a preview" do
    [ "Sign in - Google Accounts", "Just a moment...", "Login • Instagram", "404 Not Found" ].each do |title|
      assert_nil fetch("https://example.com/", "<title>#{title}</title>").title, title
    end
    assert_equal "Error Correction in Quantum Computing", fetch("https://example.com/", "<title>Error Correction in Quantum Computing</title>").title
  end

  test "drops a picture that isn't https" do
    result = fetch("https://example.com/", %(<title>Hi</title><meta property="og:image" content="http://example.com/a.jpg">))

    assert_nil result.image_url
  end

  test "YouTube goes through oEmbed and keeps the fixed thumbnail" do
    json = { title: "Never Gonna Give You Up", author_name: "Rick Astley" }.to_json
    result = fetch("https://youtu.be/dQw4w9WgXcQ", json)

    assert_equal "Never Gonna Give You Up", result.title
    assert_equal "Rick Astley", result.description
    assert_equal "https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg", result.image_url
  end

  test "SoundCloud and Vimeo go through oEmbed" do
    json = { title: "Flickermood by Forss", author_name: "Forss", provider_name: "SoundCloud",
             thumbnail_url: "https://i1.sndcdn.com/artworks-t500x500.jpg" }.to_json
    result = fetch("https://soundcloud.com/forss/flickermood", json)

    assert_equal "Flickermood by Forss", result.title
    assert_equal "SoundCloud", result.site_name
    assert_equal "https://i1.sndcdn.com/artworks-t500x500.jpg", result.image_url
  end

  test "a Bluesky post's words come from the embed" do
    json = { author_name: "Bluesky (@bsky.app)", provider_name: "Bluesky Social",
             html: %(<blockquote class="bluesky-embed"><p lang="en">Hello from the sky</p>&mdash; Bluesky</blockquote>) }.to_json
    result = fetch("https://bsky.app/profile/bsky.app/post/3l6oveex3ii2l", json)

    assert_equal "Hello from the sky", result.title
    assert_equal "Bluesky (@bsky.app)", result.description
  end

  test "an oEmbed answer with no title falls back to the page's tags" do
    fetcher = LinkPreview::Fetcher.new("https://vimeo.com/76979871")
    answers = [ { provider_name: "Vimeo" }.to_json, %(<meta property="og:title" content="A film">) ]
    result = stub_method(fetcher, :get, ->(*, **) { answers.shift }) { fetcher.call }

    assert_equal "A film", result.title
  end

  test "never fetches a private address" do
    %w[http://127.0.0.1/ http://169.254.169.254/latest/meta-data/ http://[::1]/ ftp://example.com/].each do |url|
      assert_nil LinkPreview::Fetcher.call(url), url
    end
  end
end
