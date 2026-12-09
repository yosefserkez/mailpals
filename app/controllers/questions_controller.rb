# The question bank is managed from the admin console. These club-nested
# read routes stay only to send old links there.
class QuestionsController < ApplicationController
  def index
    redirect_to admin_questions_path
  end

  def show
    redirect_to admin_questions_path
  end
end
