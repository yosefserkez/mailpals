# /sitemap.xml: the pages search engines may index (SearchIndexable), and only those.
class SitemapsController < ApplicationController
  skip_before_action :authenticate

  def show
    @guides = Guide.all
    @packs = QuestionPack.published
  end
end
