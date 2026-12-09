# The phone's share sheet (manifest share_target, Android and desktop Chrome) posts
# photos or text here. They wait until the member picks a question, then attach to
# that answer.
class SharesController < ApplicationController
  layout "issue"

  TEXT_LIMIT = 5_000
  STAGED_FOR = 1.day

  # The share sheet posts without a CSRF token. This action only stages files for the
  # signed-in member. Attaching them to an answer is a second, CSRF-protected step.
  skip_forgery_protection only: :create
  throttle only: :create, to: 30, within: 1.hour, per: :user

  def create
    discard_staged
    images = shared_images
    text = [ params[:title], params[:text], params[:url] ].map { |part| part.to_s.strip }.compact_blank.uniq.join("\n").first(TEXT_LIMIT)

    if images.empty? && text.blank?
      redirect_to share_path, alert: "I couldn't use that. Share a photo or some text.", status: :see_other
      return
    end

    blobs = images.map do |image|
      ActiveStorage::Blob.create_and_upload!(io: image, filename: image.original_filename, content_type: image.content_type)
    end
    Rails.cache.write(cache_key, { "blob_ids" => blobs.map(&:id), "text" => text }, expires_in: STAGED_FOR)
    redirect_to share_path, status: :see_other
  end

  def show
    @staged = staged
    @blobs = staged_blobs
    @choices = @staged ? question_choices : []
  end

  def update
    unless (shared = staged)
      redirect_to share_path, alert: "That share expired. Share it again.", status: :see_other
      return
    end

    issue_question = IssueQuestion.joins(:issue).merge(Issue.in_progress).find(params.require(:issue_question_id))
    issue = issue_question.issue
    authorize! issue.club, to: :show?
    member = issue.club.active_membership(current_user)
    unless member && allowed_question_ids.include?(issue_question.id)
      redirect_to share_path, alert: "Pick one of these questions.", status: :see_other
      return
    end

    answer = Answer.find_or_initialize_by(member: member, issue_question: issue_question)
    answer.content = [ answer.content.presence, shared["text"].presence ].compact.join("\n\n") if shared["text"].present?
    answer.images.attach(staged_blobs.to_a) if staged_blobs.any?

    if answer.save
      Rails.cache.delete(cache_key)
      redirect_to club_issue_edit_reply_path(issue.club, issue),
                  notice: "Added to your answer. Give it a look before it goes out.", status: :see_other
    else
      redirect_to share_path, alert: answer.errors.full_messages.to_sentence, status: :see_other
    end
  end

  def destroy
    discard_staged
    redirect_to clubs_path, notice: "Share discarded.", status: :see_other
  end

  private

  def cache_key
    "shares/#{current_user.id}"
  end

  def staged
    Rails.cache.read(cache_key)
  end

  def staged_blobs
    ids = staged&.fetch("blob_ids", nil)
    ids.present? ? ActiveStorage::Blob.where(id: ids).unattached : ActiveStorage::Blob.none
  end

  def discard_staged
    staged_blobs.find_each(&:purge_later)
    Rails.cache.delete(cache_key)
  end

  def shared_images
    Array(params[:images]).select { |file| file.respond_to?(:content_type) }
                          .select { |file| file.content_type.in?(Answer::IMAGE_CONTENT_TYPES) && file.size <= Answer::MAX_IMAGE_SIZE }
                          .first(Answer::MAX_IMAGES)
  end

  # Open issues and the questions a share fits: photo questions for photos, text
  # questions for text only.
  def question_choices
    with_images = staged_blobs.any?
    current_user.open_issues.filter_map do |issue|
      member = issue.club.active_membership(current_user)
      questions = issue.sections_questions_answers(member).flat_map { |section| section[:questions].map { |q| q[:question] } }
      questions = questions.select { |question| with_images ? question.kind == "image" : question.kind.in?([ nil, "", "text" ]) }
      [ issue, questions ] if questions.any?
    end
  end

  def allowed_question_ids
    question_choices.flat_map { |_issue, questions| questions.map(&:id) }
  end
end
