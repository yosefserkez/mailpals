# A club's past, as one member may see it: sent issues only, the sections each issue had
# turned on, members the viewer can see (Member#can_see?), and real answers only
# (Answer.answered). The club page, the photo wall, the answers archive, club records and
# the newsletter's records all read from here, so those rules can't drift.
class Scrapbook
  # One club record: who holds it (ties hold it together) and the number behind it.
  Record = Data.define(:key, :emoji, :title, :members, :count) do
    def summary
      key == :streak ? "#{count} in a row" : "#{count} #{Scrapbook::RECORD_NOUNS.fetch(key).pluralize(count)}"
    end
  end

  COLLAGE_SIZE = 4
  RECORD_NOUNS = { answers: "answer", issues: "issue", photos: "photo" }.freeze
  RECORDS = [
    [ :answers, "✍️", "Most answers" ],
    [ :issues, "🗓️", "Shows up most" ],
    [ :photos, "📸", "Most photos" ],
    [ :streak, "🔥", "On a roll" ]
  ].freeze

  attr_reader :club, :viewer

  def initialize(club, viewer)
    @club = club
    @viewer = viewer
  end

  def sent_issues
    club.issues.where.not(sent_at: nil)
  end

  # Real answers in sent issues. With member, only that member's.
  def answers(member: nil)
    scope = Answer.answered
                  .joins(issue_question: :issue)
                  .where(issues: { club_id: club.id })
                  .where.not(issues: { sent_at: nil })
                  .where(member_id: visible_member_ids)
                  .where("EXISTS (SELECT 1 FROM json_each(issues.sections) WHERE json_each.value = issue_questions.section)")
    member ? scope.where(member_id: member.id) : scope
  end

  # Photo attachments on those answers, newest issue first, ready to show as thumbnails.
  def photos(member: nil)
    photo_scope(member: member)
      .order("issues.sent_at DESC, issue_questions.id, answers.id, active_storage_attachments.id")
      .includes(blob: { variant_records: { image_attachment: :blob } }, record: [ :member, { issue_question: :issue } ])
  end

  # { issue_id => count } for the past issue list.
  def answer_counts
    @answer_counts ||= answers.group("issue_questions.issue_id").count
  end

  def photo_counts
    @photo_counts ||= photo_scope.group("issues.id").count
  end

  # { issue_id => [attachment, ...] }: up to COLLAGE_SIZE of each issue's photos, picked at
  # random on each visit, for the past issue covers. One query for the whole club.
  def cover_collages
    @cover_collages ||= begin
      ids = photo_scope.pluck("issues.id", "active_storage_attachments.id")
                       .group_by(&:first).transform_values { |pairs| pairs.map(&:last).sample(COLLAGE_SIZE) }
      attachments = ActiveStorage::Attachment.where(id: ids.values.flatten)
                                             .includes(blob: { variant_records: { image_attachment: :blob } })
                                             .index_by(&:id)
      ids.transform_values { |list| list.filter_map { |id| attachments[id] } }
    end
  end

  # Sent issues that have at least one answer, newest first (oldest first with :asc).
  def answered_issues(direction = :desc)
    sent_issues.where(id: answer_counts.keys).order(sent_at: direction, id: direction)
  end

  # The club's records, best first in a fixed order. Empty until an answer goes out.
  def records
    @records ||= RECORDS.filter_map do |key, emoji, title|
      counts = record_counts(key).slice(*record_members.map(&:id))
      best = counts.values.max.to_i
      next if best.zero?

      Record.new(key: key, emoji: emoji, title: title, members: record_members.select { |m| counts[m.id] == best }, count: best)
    end
  end

  # The viewer's own numbers, or nil when they have nothing yet.
  def mine
    return unless viewer&.active?

    numbers = { answers: record_counts(:answers)[viewer.id].to_i,
                photos: record_counts(:photos)[viewer.id].to_i,
                streak: record_counts(:streak)[viewer.id].to_i }
    numbers if numbers.values.any?(&:positive?)
  end

  private

  def visible_member_ids
    @visible_member_ids ||= viewer ? club.visible_members(viewer).map(&:id) : []
  end

  # Records go to current members only: someone who left shouldn't hold the top spot.
  def record_members
    @record_members ||= club.members.active.where(id: visible_member_ids).order(:id).to_a
  end

  def photo_scope(member: nil)
    ActiveStorage::Attachment.where(record_type: "Answer", name: "images", record_id: answers(member: member).select(:id))
                             .joins("INNER JOIN answers ON answers.id = active_storage_attachments.record_id")
                             .joins("INNER JOIN issue_questions ON issue_questions.id = answers.issue_question_id")
                             .joins("INNER JOIN issues ON issues.id = issue_questions.issue_id")
  end

  def record_counts(key)
    @record_counts ||= {}
    @record_counts[key] ||= case key
    when :answers then answers.group(:member_id).count
    when :issues then answers.group(:member_id).distinct.count("issue_questions.issue_id")
    when :photos then photo_scope.group("answers.member_id").count
    when :streak then streaks
    end
  end

  # Issues answered in a row, counting back from the latest issue anyone answered. An
  # issue nobody answered doesn't break a streak: it never went out as a newsletter.
  def streaks
    answered = answers.distinct.pluck(:member_id, "issue_questions.issue_id")
                      .group_by(&:first).transform_values { |pairs| pairs.map(&:last).to_set }
    order = answered_issues.pluck(:id)
    answered.transform_values { |ids| order.take_while { |id| ids.include?(id) }.size }
  end
end
