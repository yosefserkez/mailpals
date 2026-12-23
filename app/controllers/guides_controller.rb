# Public pages for people who search for a group newsletter. Guide lists them.
class GuidesController < ApplicationController
  include SearchIndexable

  skip_before_action :authenticate
  before_action :set_session
  layout "guide"

  def index
    @guides = Guide.all
  end

  def show
    @guide = Guide.find(params[:slug])
    @question_pack = QuestionPack.all.find { |pack| pack.guide == @guide.slug }
    render @guide.template
  end
end
