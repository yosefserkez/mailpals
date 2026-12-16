# Lets search engines and AI assistants index a controller's pages. Every other response
# carries "X-Robots-Tag: noindex" (config/application.rb), so clubs, members, answers,
# photos, invite links and email token links stay out. Include this only for pages that
# are the same for every visitor and hold nothing from a club.
module SearchIndexable
  extend ActiveSupport::Concern

  included do
    before_action :allow_indexing
  end

  private

  # The layout gives indexed pages a canonical URL (shared/_meta_tags).
  def allow_indexing
    response.headers.delete("X-Robots-Tag")
    @search_indexed = true
  end
end
