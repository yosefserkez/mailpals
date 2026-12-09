require "test_helper"

# url_for(hash) honours :host and :protocol keys, so building a link from
# request params lets a crafted query string point it off-site or at a
# javascript: URL. Build such links from request.path plus to_query instead.
class LinkBuilderGuardTest < ActiveSupport::TestCase
  UNSAFE = /url_for\(\s*(request\.(query_parameters|params)|params)\b/

  test "no view or helper passes request params to url_for" do
    offenders = Dir[Rails.root.join("app/{views,helpers,controllers,components}/**/*.{erb,rb}")].select do |path|
      File.read(path).match?(UNSAFE)
    end
    assert_empty offenders.map { |p| p.delete_prefix("#{Rails.root}/") },
      "Build links from request.path and query_parameters.to_query, not url_for(params)."
  end
end
