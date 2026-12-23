class Club < ApplicationRecord
  has_many :issues, dependent: :destroy
  has_many :members, dependent: :destroy
  has_many :active_members, -> { active }, class_name: "Member"
  has_many :pending_issues, -> { unsent.chronological }, class_name: "Issue"

  # The QuestionPack a new club starts with. Not saved: only the issues generated along
  # with the club draw from it.
  attr_accessor :question_pack

  PAUSE_REASONS = %w[owner admin inactivity].freeze
  SCHEDULE_ATTRIBUTES = %w[delivery_frequency delivery_day delivery_time timezone].freeze
  QUIET_ISSUES_BEFORE_PAUSE = 3
  QUIET_DAYS_BEFORE_PAUSE = 14

  validates :title, presence: true
  validates :title, length: { maximum: 60 }, safe_text: true, if: :will_save_change_to_title?
  validates :invite_code, presence: true, uniqueness: true
  validates :default_number_questions, presence: true, numericality: { greater_than: 0, less_than: 5 }
  validates :timezone, inclusion: { in: ActiveSupport::TimeZone.all.map(&:name) }
  validates :paused_reason, inclusion: { in: PAUSE_REASONS }, allow_nil: true

  # A group letter (GroupLetter): a club that runs once, for the honoree. It has one issue
  # and no schedule. HonoreeLetter mails it to honoree_email, a stranger's address someone
  # typed in, so both fields are checked here whichever form they come from.
  HONOREE_NAME_LENGTH = 40
  normalizes :honoree_name, with: ->(name) { name.gsub(/[[:cntrl:]\u202A-\u202E\u2066-\u2069]/, " ").squish }
  normalizes :honoree_email, with: ->(email) { email.strip.downcase.presence }
  validates :honoree_name, presence: true, length: { maximum: HONOREE_NAME_LENGTH }, safe_text: true,
                           if: -> { one_off? && (new_record? || will_save_change_to_honoree_name?) }
  validates :honoree_email, format: { with: URI::MailTo::EMAIL_REGEXP, message: "doesn't look right" }, length: { maximum: 254 },
                            allow_nil: true, if: :will_save_change_to_honoree_email?
  validate :honoree_stays_out_of_the_club, if: -> { one_off? && will_save_change_to_honoree_email? }
  validate :honoree_is_final, on: :update, if: -> { will_save_change_to_honoree_name? || will_save_change_to_honoree_email? }

  after_initialize :set_defaults, if: :new_record?
  after_initialize :generate_invite_code, if: :new_record?

  before_save :stamp_pause_state, if: :will_save_change_to_active?
  before_save :clear_countdown, if: :schedule_changing?
  after_create :generate_issues
  after_update :update_live_issue, if: :saved_change_to_sections?
  after_update :handle_active_change, if: :saved_change_to_active?
  after_update :recalculate_issue_dates, if: -> { SCHEDULE_ATTRIBUTES.any? { |attr| saved_change_to_attribute?(attr) } }
  accepts_nested_attributes_for :members, allow_destroy: true, reject_if: :all_blank

  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  # Clubs with at least two people in them. See #alone?.
  scope :with_company, -> { where(id: Member.active.group(:club_id).having("COUNT(*) >= 2").select(:club_id)) }
  scope :winding_down, -> { active.where(empty_issue_count: 1..) }
  # A legacy paused club with no stored reason counts as an owner pause, like #pause_reason.
  scope :paused_for, ->(reason) {
    reasons = reason.to_s == "owner" ? [ "owner", nil ] : reason.to_s
    inactive.where(paused_reason: reasons)
  }

  # Base scopes for analytics
  scope :with_member_count, -> {
    joins(:active_members)
      .select("clubs.*, COUNT(members.id) as member_count")
      .group(:id)
  }

  scope :with_next_delivery, -> {
    left_joins(:pending_issues)
      .select("clubs.*, MIN(issues.deliver_at) as next_delivery")
      .group(:id)
  }

  def self.delivery_frequencies
    { daily: 1, weekly: 7, biweekly: 14, monthly: 28, quarterly: 90, yearly: 365 }
  end

  def self.delivery_times
    { morning: 8, afternoon: 12, evening: 18 }
  end

  def self.delivery_days
    { monday: 1, tuesday: 2, wednesday: 3, thursday: 4, friday: 5, saturday: 6, sunday: 7 }
  end

  def self.sections
    sections_options.keys
  end

  def self.sections_options
    {
      questions: {
        title: I18n.t("clubs.sections.questions.title"),
        description: I18n.t("clubs.sections.questions.description"),
        kind: "text",
        options: nil
      },
      photo_wall: {
        title: I18n.t("clubs.sections.photo_wall.title"),
        description: I18n.t("clubs.sections.photo_wall.description"),
        kind: "image",
        options: nil
      },
      one_good_thing: {
        title: I18n.t("clubs.sections.one_good_thing.title"),
        description: I18n.t("clubs.sections.one_good_thing.description"),
        kind: "text",
        options: nil
      },
      shout_outs: {
        title: I18n.t("clubs.sections.shout_outs.title"),
        description: I18n.t("clubs.sections.shout_outs.description"),
        kind: "text",
        options: nil
      },
      phone_a_friend: {
        title: I18n.t("clubs.sections.phone_a_friend.title"),
        description: I18n.t("clubs.sections.phone_a_friend.description"),
        kind: "text",
        options: nil
      },
      check_it_out: {
        title: I18n.t("clubs.sections.check_it_out.title"),
        description: I18n.t("clubs.sections.check_it_out.description"),
        kind: "text",
        options: nil
      },
      announcements: {
        title: I18n.t("clubs.sections.announcements.title"),
        description: I18n.t("clubs.sections.announcements.description"),
        kind: "text",
        options: nil
      }
    }
  end

  def membership(user)
    members.find_by(user: user)
  end

  # Everyone in the club, accepted and pending, can't pass this (InviteLimits).
  def member_cap
    member_limit || InviteLimits::MAX_MEMBERS_PER_CLUB
  end

  # Nobody has joined the person who started it. A club of one gets no reminders and no
  # crickets: there's nobody to write to yet. Its owner can still answer, and an issue
  # with a real answer still goes out.
  def alone?
    active_members.limit(2).count < 2
  end

  def full?
    members.count >= member_cap
  end

  # A club people actually use: invitees accepted, and an issue went out with answers
  # from more than one person. It's what earns its owner more clubs (ClubLimits) and
  # lifts the cap on pending invitations (InviteLimits::MAX_PENDING_UNPROVEN).
  def proven?
    return false if active_members.where.not(role: :owner).count < ClubLimits::PROVEN_MEMBERS

    Answer.answered.joins(issue_question: :issue)
          .where(issues: { club_id: id }).where.not(issues: { sent_at: nil })
          .group("issues.id").having("COUNT(DISTINCT answers.member_id) >= ?", ClubLimits::PROVEN_WRITERS)
          .exists?
  end

  # Pending invitees (activated_at: nil) are not members yet. They can only accept or
  # decline, so the policy helpers below look at active memberships only.
  def active_membership(user)
    active_members.find_by(user: user)
  end

  def is_member?(user)
    active_membership(user).present?
  end

  def is_owner?(user)
    active_membership(user)&.owner?
  end

  def owner_name
    owner.display_name
  end

  def owner
    members.find_by(role: :owner)
  end

  def can_manage?(user)
    member = active_membership(user)
    member&.admin? || member&.owner?
  end

  def letter_sent?
    one_off? && issues.where.not(sent_at: nil).exists?
  end

  def honoree_a_member?
    honoree_email.present? && members.any? { |member| member.user&.email == honoree_email }
  end

  # The letter is out and the group wants more: a normal club from here on, with its next
  # issue open. The honoree isn't added. False when there's no sent letter.
  def keep_going!
    with_lock do
      return false unless letter_sent?

      update!(one_off: false, show_stats: true)
      generate_issues
    end
    true
  end

  def active_sections
    sections.map(&:to_sym)
  end

  def inactive?
    !active
  end

  # Why the club is paused, or nil while it is active. Clubs paused before reasons were
  # recorded have no stored reason; treat those as an owner's choice.
  def pause_reason
    return nil if active?
    paused_reason.presence || "owner"
  end

  def winding_down?
    active? && empty_issue_count.positive?
  end

  def paused_for_inactivity?
    pause_reason == "inactivity"
  end

  def suspended_by_admin?
    pause_reason == "admin"
  end

  def pause_for_inactivity!
    update!(active: false, paused_reason: "inactivity")
  end

  # Returns :quiet, :silent or :paused.
  def handle_quiet_issue(issue)
    self.empty_issue_count += 1
    self.first_empty_issue_at = issue.deliver_at if empty_issue_count == 1
    save!

    if pause_point?(empty_issue_count, issue.deliver_at)
      recipients = members.active.to_a
      pause_for_inactivity!
      recipients.each { |member| Notifier.deliver_later(NappingNotification, member) }
      return :paused
    end

    return :silent if alone?

    issues_left = quiet_issues_left(issue)
    return :silent unless empty_issue_count == 1 || issues_left == 1

    next_issue = issues.unsent.order(:deliver_at).first
    members.active.each do |member|
      Notifier.deliver_later(QuietIssueNotification, member, issue, next_issue, issues_left)
    end
    :quiet
  end

  def wake_by(member)
    update!(active: true)
    members.active.select(&:can_manage?).each do |manager|
      Notifier.deliver_later(WokenNotification, manager, member)
    end
  end

  def reset_countdown!
    update_columns(empty_issue_count: 0, first_empty_issue_at: nil) if empty_issue_count.positive?
  end

  # An admin suspension always wins over any earlier pause, and the new pause time
  # invalidates wake-up links sent for the earlier one.
  def suspend_by_admin
    self.paused_reason = "admin"
    self.paused_at = Time.current
  end

  def current_issue
    issues.in_progress.first
  end

  def upcoming_issue
    issues.upcoming.first
  end

  def invite_code_url
    base_url = Rails.env.production? ? "https://mailpals.net" : "http://localhost:3000"
    "#{base_url}/join/#{invite_code}"
  end

  def self.admin_only_sections
    [ :announcements ]
  end

  def generate_issue(open_at, deliver_at)
    issues.create!(
      title: "Issue ##{issues.count + 1}",
      open_at: open_at,
      deliver_at: deliver_at,
      sections: active_sections
    )
  end

  def generate_issues
    # GroupLetter makes a letter's only issue.
    return if !active || one_off?

    current_issue = issues.unsent.order(deliver_at: :asc).first
    next_issue = issues.unsent.order(deliver_at: :asc).second

    if current_issue.nil?
      open_at = Date.current
      deliver_at = calculate_delivery_datetime(open_at)
      current_issue = generate_issue(open_at, deliver_at)
    end

    if next_issue.nil?
      open_at = current_issue.deliver_at
      deliver_at = calculate_delivery_datetime(open_at)
      generate_issue(open_at, deliver_at)
    end
  end

  def notify_club_of_delivery(issue)
      generate_issues
  end

  # Used for hiding respons from one member to another
  def visible_members(member)
    members.select { |m| member.can_see?(m) }
  end

  def next_delivery_date
    issues.unsent.order(deliver_at: :asc).first.deliver_at
  end

  private

  def set_defaults
    self.sections ||= Club.sections
    self.delivery_frequency ||= 14 # biweekly
    self.delivery_time ||= 8 # 8am
    self.delivery_day ||= 0 # Monday
    self.active = true if active.nil?
    self.default_number_questions ||= 1
    self.timezone ||= owner&.timezone || Time.zone.name
  end

  def generate_invite_code
    self.invite_code = SecureRandom.hex(12)
  end

  def update_live_issue
    issues.unsent.each do |issue|
      issue.sections = active_sections
      issue.save!
    end
  end

  # Calculate the delivery datetime based on the start datetime and the delivery frequency
  # If the delivery frequency is weekly or more, deliver on the specified day of the week (+- the offset)
  # Otherwise, deliver every delivery_frequency days
  # For example if the delivery frequency is 7 (weekly) and the delivery day is 2 (Tuesday), and today is Monday, the next delivery datetime will be 8 days from today, the Tuesday after tomorrow.
  def calculate_delivery_datetime(from)
    from_in_timezone = from.in_time_zone(timezone)
    d_day = from_in_timezone.beginning_of_day + delivery_frequency.days
    d_day = adjust_to_delivery_day(d_day) if delivery_frequency >= 7

    d_day = d_day.change(hour: delivery_time)
    d_day = ensure_future_date(d_day)

    d_day
  end

  # Adjust the date to the correct day of the week
  # If the date is not on the correct day of the week, look back up to 4 days to find the correct day
  # If no matching day is found, look forward from the date to find the next correct day
  # This ensures the delivery is always on the correct day of the week but not too far in the future when first created.
  def adjust_to_delivery_day(date)
    # Calculate the target day of the week (0-6, where 0 is Sunday)
    target_wday = delivery_day % 7

    # Check up to 4 days before the given date
    days_to_check = -4..0

    days_to_check.each do |offset|
      check_date = date + offset.days
      # If we find a date matching the target day of the week, return it
      return check_date if check_date.wday == target_wday
    end

    # If no matching day is found in the past 4 days,
    # calculate the next occurrence of the target day
    date + ((target_wday - date.wday) % 7).days
  end

  def ensure_future_date(date)
    date += delivery_frequency.days while date <= Time.current
    date
  end

  def recalculate_issue_dates
    return if one_off? # The letter goes out on its day, whatever the schedule says.

    issues = self.issues.unsent.order(deliver_at: :asc)
    issues.each_with_index do |issue, index|
      if index == 0
        issue.update!(deliver_at: calculate_delivery_datetime(issue.open_at))
      else
        open_at = issues[index - 1].deliver_at
        issue.update!(
          open_at: open_at,
          deliver_at: calculate_delivery_datetime(open_at)
        )
      end
    end
  end

  # Dates, not times, in the club's timezone: job lag and DST shifts must not move the
  # pause by an issue.
  def pause_point?(count, deliver_at)
    count >= QUIET_ISSUES_BEFORE_PAUSE &&
      local_date(deliver_at) >= local_date(first_empty_issue_at) + QUIET_DAYS_BEFORE_PAUSE
  end

  # How many more quiet issues, on the current schedule, until the club pauses.
  def quiet_issues_left(issue)
    (1..).find { |n| pause_point?(empty_issue_count + n, issue.deliver_at + (n * delivery_frequency).days) }
  end

  def local_date(time)
    time.in_time_zone(timezone).to_date
  end

  def stamp_pause_state
    if active?
      self.paused_reason = nil
      self.paused_at = nil
      clear_countdown
    else
      self.paused_reason ||= "owner"
      self.paused_at = Time.current
    end
  end

  def schedule_changing?
    persisted? && SCHEDULE_ATTRIBUTES.any? { |attr| will_save_change_to_attribute?(attr) }
  end

  def clear_countdown
    self.empty_issue_count = 0
    self.first_empty_issue_at = nil
  end

  def handle_active_change
    if one_off?
      reschedule_missed_letter if active?
    elsif active?
      generate_issues
    else
      issues.unsent.destroy_all
    end
  end

  # A pause holds a letter back and keeps what people wrote (Issue#deliver skips a paused
  # club). If its day passed meanwhile, it goes out the next morning, which leaves the
  # owner time to look it over.
  def reschedule_missed_letter
    issue = issues.unsent.first
    return if issue.nil? || issue.deliver_at.future?

    issue.update!(deliver_at: Time.current.in_time_zone(timezone).beginning_of_day.advance(days: 1).change(hour: GroupLetter::HOUR))
  end

  def honoree_stays_out_of_the_club
    errors.add(:honoree_email, "belongs to someone who's already in the group") if honoree_a_member?
  end

  def honoree_is_final
    errors.add(:base, "This letter already went out, so you can't change who it's for.") if honoree_sent_at || letter_sent?
  end
end
