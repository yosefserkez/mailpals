class Issue < ApplicationRecord
  belongs_to :club
  has_many :issue_questions, dependent: :destroy
  has_many :answers, through: :issue_questions
  has_many :issue_skips, dependent: :delete_all

  accepts_nested_attributes_for :issue_questions, allow_destroy: true, reject_if: :all_blank

  validates :title, presence: true
  validates :title, length: { maximum: 60 }, safe_text: true, if: :will_save_change_to_title?
  validate :no_updates_after_sent, on: :update

  before_validation :set_defaults
  before_save :clean_inputs
  before_destroy :remove_all_jobs_for_issue
  after_create :generate_questions, :generate_sections
  after_create :schedule_reminders, :schedule_delivery
  after_update :reschedule_reminders, :reschedule_delivery, if: :saved_change_to_deliver_at?

  REMINDER_INTERVALS = [ 1.month, 1.week, 3.days, 1.day ].freeze

  scope :in_progress, -> { where("open_at < ? AND deliver_at > ? AND sent_at IS NULL", Time.current, Time.current) }
  scope :upcoming, -> { where("deliver_at > ?", Time.current) }
  scope :sent, -> { where("sent_at IS NOT NULL").order(sent_at: :desc) }
  scope :unsent, -> { where(sent_at: nil) }
  scope :deliverable, -> { where("deliver_at <= ? AND sent_at IS NULL", Time.current) }
  scope :chronological, -> { order(:deliver_at) }

  def questions
    issue_questions.where(section: "questions")
  end

  def questions_grouped_by_section
    sort_order = Club.sections
    issue_questions.group_by(&:section).sort_by { |section, _| sort_order.index(section.to_sym) }
  end

  # Used to get a members answers or all answers for the issue, grouped by section
  # @param member [Member, nil] The member to get answers for, or nil for all answers
  # @return [[{:key=>"", <ClubSection>, :questions=>[{question: <IssueQuestion>, answers: [<Answer>]}]}] An array of hashes containing the section, questions, and answers for the issue
  def sections_questions_answers(member = nil, visible_members = nil)
    # For non-admins, exclude admin only sections when viewing own answers
    exclude = member && !member&.can_manage? ? Club.admin_only_sections.map(&:to_s) : []
    sections = self.sections - exclude
    answer = proc { |q|
      if member
        [ q.answers.find_or_initialize_by(member: member) ]
      else
        visible_members ? q.answers.where(member: visible_members) : q.answers
      end
    }
    sections.map do |section|
      {
        key: section,
        questions: issue_questions.in_section(section).map do |q|
          { question: q, answers: answer.call(q) }
        end
      }
    end.reject { |section| section[:questions].empty? }
  end

  def issue_answers
    answers.includes(:issue_question).group_by { |a| a.issue_question.section }
  end

  def generate_sections
    # Exclude the questions section because it is handled separately
    excluded_sections = [ :questions ]
    Club.sections.each do |key|
      next if excluded_sections.include?(key)
      option = Club.sections_options[key]
      issue_questions.create!(title: option[:title], prompt: option[:description], section: key.to_s, asked_by: "MailPals", kind: option[:kind], options: option[:options])
    end
  end

  def generate_questions(count = club.default_number_questions)
    return if club.one_off? # GroupLetter adds questions that fit the occasion.
    return unless sections.include?("questions")

    if club.question_pack
      asked = IssueQuestion.joins(:issue).where(issues: { club_id: club.id }).pluck(:prompt)
      issue_questions.create!(club.question_pack.draw(count, except: asked))
    else
      questions = Question.order("RANDOM()").limit(count)
      issue_questions.create!(questions.map { |q| q.attributes.slice("prompt", "category", "asked_by") })
    end
  end

  def in_progress?
    open_at < Time.current && deliver_at > Time.current && sent_at.nil?
  end

  def upcoming?
    open_at > Time.current && sent_at.nil?
  end

  def sent?
    sent_at.present?
  end

  def unsent?
    sent_at.nil?
  end

  # Turning the pages of the club's scrapbook: sent issues in the order they went out.
  def older_issue
    return unless sent?

    club.issues.where("sent_at < ? OR (sent_at = ? AND id < ?)", sent_at, sent_at, id).order(sent_at: :desc, id: :desc).first
  end

  def newer_issue
    return unless sent?

    club.issues.where("sent_at > ? OR (sent_at = ? AND id > ?)", sent_at, sent_at, id).order(:sent_at, :id).first
  end

  def waiting_for_reply?(member)
    in_progress? && !answered_by?(member) && !sat_out_by?(member)
  end

  # The member said "not this time" to this issue (IssueSkip). Only for that member's eyes.
  def sat_out_by?(member)
    issue_skips.exists?(member: member)
  end

  # A saved blank form does not count. Reminders and the "Answer now" button use this.
  def answered_by?(member)
    answers.where(member: member).merge(Answer.answered).exists?
  end

  def section_enabled?(section)
    sections.include?(section.to_s)
  end

  def enabled_answers
    answers.where(issue_questions: { section: sections })
  end

  def enabled_answers_for_member(member)
    enabled_answers.where(member: member)
  end

  def time_until_delivery
    deliver_at - Time.current
  end

  DELIVERY_NOTICES = {
    newsletter: "Issue sent.",
    quiet: "Nobody answered, so members got a short note instead of an empty newsletter.",
    silent: "Nobody answered. No email went out this time.",
    unwritten: "Nobody wrote, so no letter went out.",
    paused: "Nobody answered in a while, so the club is taking a nap.",
    sent: "Issue marked as sent."
  }.freeze

  def self.delivery_notice(outcome)
    DELIVERY_NOTICES.fetch(outcome, DELIVERY_NOTICES[:sent])
  end

  # Returns what went out: :newsletter, :quiet (a nobody-answered note), :silent (nothing,
  # mid-countdown), :paused (the club went to sleep), :unwritten (a group letter nobody
  # wrote in), or :sent when emails were skipped.
  def deliver(send_emails = true, notify_club = true)
    return if sent? || club.inactive?
    remove_all_jobs_for_issue
    return deliver_letter(notify_club) if send_emails && club.one_off?

    if send_emails && !empty?
      send_delivery_emails
      mark_sent(notify_club)
      club.reset_countdown!
      return :newsletter
    end

    # Mark sent and queue the next issue first: an inactivity pause deletes unsent issues,
    # and the nobody-answered note links to the next one.
    mark_sent(notify_club)
    return :sent unless send_emails

    club.handle_quiet_issue(self)
  end

  # A group letter: the newsletter to members, then the letter to the person it's for or a
  # word to the owner (LetterJob). No crickets, no countdown. Marked sent last, so a failed
  # job can run again; the letter itself still goes once (HonoreeLetter).
  def deliver_letter(notify_club)
    unwritten = empty?
    send_delivery_emails unless unwritten
    LetterJob.perform_later(self)
    mark_sent(notify_club)
    unwritten ? :unwritten : :newsletter
  end
  private :deliver_letter

  def mark_sent(notify_club)
    update!(sent_at: Time.current)
    club.notify_club_of_delivery(self) if notify_club
  end
  private :mark_sent

  # True when no answer has words or a picture. The answer form saves a row for every
  # question, blank ones included, so rows alone don't count.
  def empty?
    enabled_answers.with_attached_images.all?(&:unanswered?)
  end

  def send_delivery_emails
    return if club.inactive?

    club.members.active.each do |member|
      Notifier.deliver_later(IssueDeliveredNotification, member, self)
    end
  end

  # The 1-day reminder fits whenever an earlier one does, so it is always the last one sent.
  def send_reminder_emails(interval = nil)
    return unless in_progress? && club.active? && !club.alone?

    final = interval.present? && interval <= 1.day
    due = interval.present? ? deliver_at - interval : Time.current
    club.members.active.includes(:user).each do |member|
      next unless waiting_for_reply?(member)
      next if covered_by_weekly_note?(member.user, interval, final)

      # Members we reach by push get NudgePlanner's paced nudges instead (ReminderNotification).
      wait = ReminderStagger.wait_for(member, self, due: due)
      Notifier.deliver_later(ReminderNotification, member, self, final: final, wait: wait)
    end
  end

  # The Sunday note (WeeklyNote) stands in for the earlier reminders, so only members
  # who turned it off get those. The last-day reminder goes to everyone, unless a note
  # went out in the 12 hours before: it already listed this issue.
  def covered_by_weekly_note?(user, interval, final)
    return false if interval.nil? || user.weekly_note_opted_out?
    return true unless final

    user.weekly_note_sent_at.present? && user.weekly_note_sent_at > 12.hours.ago
  end
  private :covered_by_weekly_note?

  # When this issue's reminders go out (see schedule_reminders).
  def reminder_times
    REMINDER_INTERVALS.select { |interval| reminder_fits?(interval) }.map { |interval| deliver_at - interval }
  end

  # Members with a real answer (words or a picture). The form saves blank rows too.
  def answered_member_ids
    enabled_answers.with_attached_images.reject(&:unanswered?).map(&:member_id).uniq
  end

  # When the first reminder goes out under the scheduling rule, or nil when none fits.
  def first_reminder_at
    interval = REMINDER_INTERVALS.find { |i| reminder_fits?(i) }
    interval && deliver_at - interval
  end

  def undeliver
    update(sent_at: nil)
  end

  def reschedule_reminders_and_delivery
    reschedule_reminders
    reschedule_delivery
  end

  private

  def set_defaults
    return if club.nil?
    self.sections ||= club.active_sections
    self.title ||= "Issue ##{club.issues.count + 1}"
    self.deliver_at ||= Time.current.in_time_zone(club.timezone).beginning_of_day + club.frequency_in_days.days + club.delivery_time_in_hours.hours
    self.open_at ||= self.deliver_at - 7.days
  end

  def clean_inputs
    self.sections = sections.reject(&:blank?)
    self.deliver_at = deliver_at.change(sec: 0)
    self.open_at = open_at.change(sec: 0)
  end

  # A reminder goes out at each interval before delivery that is still in the future and
  # at least a day after the issue opens.
  def schedule_reminders
    REMINDER_INTERVALS.each do |interval|
      schedule_reminder(interval) if reminder_fits?(interval) && deliver_at - interval > Time.current
    end
  end

  def reminder_fits?(interval)
    deliver_at - interval >= open_at + 1.day
  end

  def schedule_delivery
    IssueDeliveryJob.set(wait_until: deliver_at.in_time_zone(club.timezone)).perform_later(id)
  end

  def schedule_reminder(interval)
    reminder_time = deliver_at.in_time_zone(club.timezone) - interval
    IssueReminderJob.set(wait_until: reminder_time).perform_later(id, interval)
  end

  def reschedule_reminders
    jobs_for_issue("IssueReminderJob").each(&:destroy)
    schedule_reminders
  end

  def reschedule_delivery
    jobs_for_issue("IssueDeliveryJob").each(&:destroy)
    schedule_delivery
  end

  def remove_all_jobs_for_issue
    jobs_for_issue.each(&:destroy!)
  end

  # TODO: do better
  def jobs_for_issue(class_name = nil, id = self.id)
    jobs = class_name ? SolidQueue::Job.where(class_name: class_name) : SolidQueue::Job.all
    jobs.select { |job| job.arguments["arguments"].include?(id) }
  end

  def no_updates_after_sent
    if sent_at_was.present? && (changes.keys - [ "sent_at" ]).any?
      errors.add(:base, "This issue already went out, so you can't change it.")
    end
  end
end
