class Admin::QuestionsController < AdminController
  include Admin::Paginatable

  before_action :set_question, only: %i[edit update destroy]

  def index
    scope = Question.all
    scope = scope.where(category: params[:category]) if params[:category].present?
    scope = scope.where("prompt LIKE ?", "%#{Question.sanitize_sql_like(params[:q])}%") if params[:q].present?

    @categories = Question.where.not(category: [ nil, "" ]).distinct.order(:category).pluck(:category)
    @questions = paginate(apply_sort(scope, { "created" => :created_at, "category" => :category, "prompt" => :prompt }, default: "created"))
  end

  def new
    @question = Question.new
  end

  def create
    @question = Question.new(question_params)
    if @question.save
      audit!("question.create", @question, question_params.to_h)
      redirect_to admin_questions_path, notice: "Question created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @question.update(question_params)
      audit!("question.update", @question, @question.saved_changes.except("updated_at"))
      redirect_to admin_questions_path, notice: "Question updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @question.destroy!
    audit!("question.delete", @question, prompt: @question.prompt, category: @question.category)
    redirect_to admin_questions_path, notice: "Question deleted."
  end

  private

  def set_question
    @question = Question.find(params[:id])
  end

  def question_params
    params.require(:question).permit(:prompt, :category, :asked_by)
  end
end
