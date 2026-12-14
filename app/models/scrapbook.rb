# A club's past, as one member may see it: sent issues only, the sections each issue had
# turned on, members the viewer can see (Member#can_see?), and real answers only
# (Answer.answered). The club page, the photo wall, the answers archive, club records and
# the newsletter's records all read from here, so those rules can't drift.
class Scrapbook
  # One club record: who holds it (ties hold it together) and the number behind it.
  Record = Data.define(:key, :doodle, :title, :members, :count) do
    def summary
      key == :streak ? "#{count} in a row" : "#{count} #{Scrapbook::RECORD_NOUNS.fetch(key).pluralize(count)}"
    end
  end

  # One written answer quoted on an issue's cover, to draw the member in.
  Glimpse = Data.define(:prompt, :excerpt, :name)

  COLLAGE_SIZE = 4
  STACK_SIZE = 2 # photos peeking out behind a cover's last one when there are more
  GLIMPSE_LENGTH = 180
  RECORD_NOUNS = { answers: "answer", issues: "issue", photos: "photo" }.freeze
  RECORDS = [
    [ :answers, "writing", "Most answers" ],
    [ :issues, "calendar", "Shows up most" ],
    [ :photos, "photo_wall", "Most photos" ],
    [ :streak, "streak", "On a roll" ]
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

  # { issue_id => [attachment, ...] }: up to COLLAGE_SIZE of each issue's photos for its
  # cover, so everyone who sent photos shows up: each person's first photo, people in a
  # random order, then each one's second, and so on. A person's photos go question by
  # question, each answer's in the order they put them (Answer.order_photos).
  def cover_collages
    @cover_collages ||= cover_picks.transform_values { |list| list.first(COLLAGE_SIZE) }
  end

  # { issue_id => [attachment, ...] }: the next STACK_SIZE photos after the collage, picked
  # the same way, to peek out behind its last photo as a little pile (issues/_photo_stack).
  # Only issues with more photos than their cover shows.
  def cover_stacks
    @cover_stacks ||= cover_picks.transform_values { |list| list.drop(COLLAGE_SIZE) }.reject { |_id, list| list.empty? }
  end

  def cover_picks
    @cover_picks ||= begin
      rows = photo_scope.order("issue_questions.id", "answers.id")
                        .pluck("issues.id", "answers.member_id", "answers.id", "answers.photo_order",
                               "active_storage_attachments.id", "active_storage_attachments.blob_id")
      ids = rows.group_by(&:first).transform_values { |issue_rows| take_turns(issue_rows) }
      attachments = ActiveStorage::Attachment.where(id: ids.values.flatten)
                                             .includes(blob: { variant_records: { image_attachment: :blob } }, record: :member)
                                             .index_by(&:id)
      ids.transform_values { |list| list.filter_map { |id| attachments[id] } }
    end
  end

  # { issue_id => Glimpse }: one written answer to a text question of each issue, picked at
  # random on each visit and cut on a word, for the covers. One query for ids, one to load.
  def glimpses
    @glimpses ||= begin
      ids = answers.where(issue_questions: { kind: "text" })
                   .where("TRIM(COALESCE(answers.content, ''), ' ' || char(9) || char(10) || char(13)) <> ''")
                   .pluck("issue_questions.issue_id", "answers.id")
                   .group_by(&:first).transform_values { |pairs| pairs.sample.last }
      picked = Answer.where(id: ids.values).includes(:member, :issue_question).index_by(&:id)
      ids.transform_values do |id|
        answer = picked.fetch(id)
        Glimpse.new(prompt: answer.issue_question.prompt,
                    excerpt: answer.content.squish.truncate(GLIMPSE_LENGTH, separator: " ", omission: "…"),
                    name: answer.member.first_name)
      end
    end
  end

  # Sent issues that have at least one answer, newest first (oldest first with :asc).
  def answered_issues(direction = :desc)
    sent_issues.where(id: answer_counts.keys).order(sent_at: direction, id: direction)
  end

  # The club's records, best first in a fixed order. Empty until an answer goes out.
  def records
    @records ||= RECORDS.filter_map do |key, doodle, title|
      counts = record_counts(key).slice(*record_members.map(&:id))
      best = counts.values.max.to_i
      next if best.zero?

      Record.new(key: key, doodle: doodle, title: title, members: record_members.select { |m| counts[m.id] == best }, count: best)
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

  # Attachment ids for one issue's collage: rounds of one photo per person, people shuffled
  # each round, until the collage is full.
  def take_turns(rows)
    queues = rows.group_by { |row| row[1] }.values.map do |person|
      person.group_by { |row| row[2] }.values.flat_map do |answer_rows|
        order = answer_rows.first[3]
        order = JSON.parse(order) if order.is_a?(String)
        position = Array(order).map(&:to_s).each_with_index.to_h
        answer_rows.sort_by { |row| [ position.fetch(row[5].to_s, position.size), row[4] ] }.map { |row| row[4] }
      end
    end

    picks = []
    limit = COLLAGE_SIZE + STACK_SIZE
    while picks.size < limit && queues.any?(&:any?)
      queues.select(&:any?).shuffle.each { |queue| picks << queue.shift if picks.size < limit }
    end
    picks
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
