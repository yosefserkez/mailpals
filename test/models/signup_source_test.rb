require "test_helper"

class SignupSourceTest < ActiveSupport::TestCase
  test "keeps another site's host, never its address" do
    assert_equal "google.com", from("/", referer: "https://www.google.com/search?q=private+things").source
    assert_equal "chatgpt.com", from("/", referer: "https://chatgpt.com/c/123").source
  end

  test "a tagged link wins over the referrer" do
    assert_equal "producthunt", from("/?ref=producthunt", referer: "https://t.co/x").source
    assert_equal "chatgpt.com", from("/?utm_source=chatgpt.com").source
  end

  test "our own pages, no referrer and a broken one count as direct" do
    assert_equal "direct", from("/", referer: "https://mailpals.net/guides").source
    assert_equal "direct", from("/").source
    assert_equal "direct", from("/", referer: "http://[bad").source
  end

  test "the page keeps guides and drops codes and tokens" do
    assert_equal "/guides/letterloop-alternatives", from("/guides/letterloop-alternatives").page
    assert_equal "/", from("/").page
    invited = from("/join/abc123secret")
    assert_equal [ "invite link", "/join" ], [ invited.source, invited.page ]
    assert_equal "/answer", from("/answer/tokentoken").page
  end

  test "odd parameters can't break it" do
    assert_equal "direct", from("/?ref[]=x").source
    assert_equal "scriptx", from("/?ref=%3Cscript%3Ex").source
    assert_equal 60, from("/?ref=#{"a" * 500}").source.size
  end

  private

  def from(path, referer: nil)
    SignupSource.from(ActionDispatch::Request.new(Rack::MockRequest.env_for("https://mailpals.net#{path}", "HTTP_REFERER" => referer)))
  end
end
