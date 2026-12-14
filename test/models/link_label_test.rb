require "test_helper"

class LinkLabelTest < ActiveSupport::TestCase
  {
    "https://www.instagram.com/p/C1a2B3c4D5e/?igsh=abc" => "Instagram post",
    "https://www.instagram.com/reel/C1a2B3c4D5e/" => "Instagram reel",
    "https://instagram.com/nasa" => "@nasa on Instagram",
    "https://canva.link/a1b2c3d4e5" => "Canva design",
    "https://x.com/nasa/status/1867000000000000000" => "Post by @nasa on X",
    "https://www.tiktok.com/@chef/video/7301234567890" => "TikTok by @chef",
    "https://docs.google.com/document/d/1AbC/edit?usp=sharing" => "Google Doc",
    "https://docs.google.com/spreadsheets/d/1AbC/edit" => "Google Sheet",
    "https://maps.app.goo.gl/AbC123" => "Google Maps",
    "https://www.google.com/maps/place/Central+Park" => "Google Maps",
    "https://artist.bandcamp.com/album/x" => "Listen on Bandcamp",
    "https://www.nytimes.com/2026/12/13/us/ufo-pentagon-report-blumenthal.html?smid=x" => "Ufo pentagon report blumenthal · nytimes.com",
    "https://en.wikipedia.org/wiki/Ralph_Blumenthal" => "Ralph Blumenthal · en.wikipedia.org",
    "https://www.amazon.com/Ninja-Air-Fryer-Black/dp/B07FDJMC9Q?ref=x" => "Ninja Air Fryer Black · amazon.com",
    "https://medium.com/@me/how-we-run-our-club-3f2a1b9c8d7e" => "How we run our club · medium.com",
    "https://example.com/a1b2c3d4/9876543210" => "example.com",
    "https://example.com/" => "example.com",
    "https://example.com/news" => "example.com"
  }.each do |url, label|
    test "labels #{url}" do
      assert_equal label, LinkLabel.for(url)
    end
  end

  test "keeps a long slug short" do
    label = LinkLabel.for("https://example.com/#{'word-' * 30}end")

    assert_operator label.length, :<=, LinkLabel::TITLE_LIMIT + " · example.com".length
  end

  test "a link it can't read stays as written" do
    assert_equal "not a url", LinkLabel.for("not a url")
  end
end
