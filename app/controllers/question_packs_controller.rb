# Public pages of questions to ask, one per kind of club. QuestionPack lists them.
class QuestionPacksController < ApplicationController
  include SearchIndexable

  skip_before_action :authenticate
  before_action :set_session
  layout "guide"

  def index
    @packs = QuestionPack.all
  end

  def show
    @question_pack = QuestionPack.find(params[:slug])
  end
end
