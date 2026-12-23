require "test_helper"

# What search engines and AI assistants may index (SearchIndexable), and what they read there.
class SearchVisibilityTest < ActionDispatch::IntegrationTest
  PUBLIC_PATHS = [ "/", "/group-letter", "/guides", *Guide.all.map { |guide| "/guides/#{guide.slug}" },
                   "/questions", *QuestionPack.published.map { |pack| "/questions/#{pack.slug}" } ].freeze

  test "public pages can be indexed and each has its own title, description and address" do
    titles, descriptions = PUBLIC_PATHS.map do |path|
      get path, params: { utm_source: "x" }
      assert_response :success
      assert_nil response.headers["X-Robots-Tag"], path
      assert_select "link[rel=canonical][href=?]", "http://www.example.com#{path}", count: 1
      assert_select "meta[property='og:url'][content=?]", "http://www.example.com#{path}", count: 1
      assert_select "meta[name='twitter:card'][content=summary_large_image]", count: 1
      assert_select "meta[property='og:image'][content^='http'][content*=share]", count: 1
      assert_select "h1", count: 1
      [ css_select("title").text, css_select("meta[name=description]").first["content"] ]
    end.transpose
    assert_equal titles.uniq, titles
    assert_equal descriptions.uniq, descriptions
  end

  test "question pages have a title and description that fit a search result" do
    PUBLIC_PATHS.grep(%r{\A/questions}).each do |path|
      get path
      assert_operator css_select("title").text.length, :<=, 60, path
      assert_operator css_select("meta[name=description]").first["content"].length, :<=, 155, path
    end
  end

  test "sign-in pages and token links stay out of search" do
    club = create_club(owner: users(:alice))
    member = club.members.first
    [ sign_in_path, sign_up_path, new_identity_password_reset_path, join_by_code_path(club.invite_code),
      answer_link_path(token: AnswerLink.token_for(member, current_issue_for(club))), answer_link_path(token: "nope"),
      unsubscribe_club_path(token: member.generate_token_for(:club_unsubscribe)),
      club_wakeup_path(token: "nope"), random_question_club_path(club), club_path(club), updates_path ].each do |path|
      get path
      assert_equal "noindex", response.headers["X-Robots-Tag"], path
      assert_select "link[rel=canonical]", count: 0
    end
  end

  test "club pages stay out of search for a member too" do
    club = create_club(owner: users(:alice))
    sign_in_as users(:alice)
    [ clubs_path, club_issues_path(club), club_members_path(club), club_photos_path(club), club_answers_path(club),
      club_issue_path(club, current_issue_for(club)), account_path, join_by_code_path(club.invite_code) ].each do |path|
      get path
      assert_response :success, path
      assert_equal "noindex", response.headers["X-Robots-Tag"], path
    end
  end

  test "photos stay out of search" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("photo"), filename: "a.png", content_type: "image/png")
    get rails_storage_redirect_path(blob)
    assert_response :redirect
    assert_equal "noindex", response.headers["X-Robots-Tag"]
    get rails_storage_proxy_path(blob)
    assert_response :success
    assert_equal "noindex", response.headers["X-Robots-Tag"]
  end

  test "the sitemap lists exactly the public pages" do
    get "/sitemap.xml"
    assert_response :success
    assert_equal "application/xml", response.media_type
    locations = Nokogiri::XML(response.body).remove_namespaces!.xpath("//url/loc").map(&:text)
    assert_equal PUBLIC_PATHS.map { |path| "http://www.example.com#{path}" }, locations
  end

  test "robots.txt allows crawling and points to the sitemap" do
    robots = Rails.public_path.join("robots.txt").read
    assert_includes robots, "Sitemap: https://mailpals.net/sitemap.xml"
    assert_no_match(/^Disallow/, robots)
  end

  test "llms.txt links every public page and states the real limits" do
    text = Rails.public_path.join("llms.txt").read
    PUBLIC_PATHS.grep(%r{\A/questions}).each { |path| assert_includes text, "(https://mailpals.net#{path})" }
    Guide.all.each { |guide| assert_includes text, "https://mailpals.net/guides/#{guide.slug}" }
    assert_includes text, "https://mailpals.net/group-letter"
    assert_includes text, "up to #{InviteLimits::MAX_MEMBERS_PER_CLUB} people"
    assert_equal 5, Answer::MAX_IMAGES, "llms.txt says up to five photos"
  end

  test "the front page's structured data matches what it shows" do
    get root_path
    graph = structured_data
    assert_equal %w[Organization WebSite SoftwareApplication FAQPage], graph.pluck("@type")
    shown = css_select("details").map { |item| [ item.at("summary").children.first.text.squish, item.at("p").text.squish ] }
    marked_up = graph.last["mainEntity"].map { |item| [ item["name"], item["acceptedAnswer"]["text"] ] }
    assert_equal shown, marked_up
    assert_empty graph[2].keys & %w[aggregateRating review]
  end

  test "a guide says what it is and links back" do
    guide = Guide.find("letterloop-alternatives")
    get guide_path(guide)
    article, breadcrumbs = structured_data
    assert_equal [ "Article", guide.title ], article.values_at("@type", "headline")
    assert_equal "BreadcrumbList", breadcrumbs["@type"]
    assert_select "a[href=?]", guides_path
    assert_select "time[datetime=?]", guide.updated_on.iso8601
    assert_select "a[href='https://www.letterloop.co/pricing']"
    assert_select "a[href='https://dearall.co/']"
    columns = css_select("thead th").size
    css_select("tbody tr").each { |row| assert_equal columns, row.css("td").size, row.at("th").text }
    assert_select "a[href=?]", sign_up_path, text: "Start a club"
  end

  test "guides work for a signed-in member" do
    sign_in_as users(:alice)
    get guide_path("start-a-group-newsletter")
    assert_response :success
    assert_select "[data-site-header]", count: 1
    assert_select "a[href=?]", clubs_path, text: "Go to your clubs"
  end

  test "the front page links every guide" do
    get root_path
    Guide.all.each { |guide| assert_select "footer a[href=?]", guide_path(guide), text: guide.title }
    assert_select "footer a[href=?]", guides_path, text: "Guides"
  end

  test "the front page links the questions" do
    get root_path
    assert_select "a[href=?]", question_packs_path
    QuestionPack.published.each { |pack| assert_select "a[href=?]", question_pack_path(pack) }
  end

  test "an unknown guide is not found" do
    get "/guides/nope"
    assert_response :not_found
  end

  private

  def structured_data
    JSON.parse(css_select("script[type='application/ld+json']").first.text).fetch("@graph")
  end
end
