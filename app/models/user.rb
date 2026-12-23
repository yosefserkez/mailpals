class User < ApplicationRecord
  UNSET_TIMEZONE = "UTC"
  # One-time cards at the top of home. "Got it" leaves them in Account settings (accounts/_app).
  TIPS = %w[install nudges start_club].freeze
  # Written in this many issues: they know how a club works and may want their own.
  START_CLUB_AFTER = 3
  # How an issue page shows an answer's photos: a sideways row, or stacked like the email.
  PHOTO_LAYOUTS = %w[row stacked].freeze

  has_secure_password

  generates_token_for :email_verification, expires_in: 2.days do
    email
  end
  generates_token_for :password_reset, expires_in: 20.minutes do
    password_salt.last(10)
  end
  # No expiry: one-click unsubscribe links in old emails must keep working.
  generates_token_for :marketing_unsubscribe
  # Turns off the Sunday note (WeeklyNote). No expiry, like the marketing one.
  generates_token_for :weekly_note_unsubscribe
  # Sent in invitation emails so a new invitee can set a password. It lasts longer than
  # a reset link, and setting the password uses it up (the salt changes).
  generates_token_for :invitation, expires_in: 7.days do
    password_salt.last(10)
  end
  # Rides on email links for members who use the app (see AppHandoff). It only lets a
  # page tell the member's app where to open, so it signs nobody in.
  generates_token_for :app_handoff, expires_in: 30.days

  has_many :members, dependent: :destroy
  has_many :clubs, through: :members
  has_many :issues, through: :clubs
  has_many :answers, through: :members
  has_many :sessions, dependent: :destroy
  has_many :events, dependent: :destroy
  has_many :sent_emails
  has_many :push_subscriptions, dependent: :delete_all
  has_many :nudges, dependent: :delete_all

  before_validation :generate_username, if: -> { username.blank? }
  before_save :downcase_email
  before_save :downcase_username

  validates :username, presence: true, uniqueness: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, allow_nil: true, length: { minimum: 6 }
  validates :name, length: { maximum: 50 }, safe_text: true, allow_blank: true, if: :will_save_change_to_name?
  validates :timezone, inclusion: { in: ActiveSupport::TimeZone.all.map(&:name) }, allow_blank: true

  before_create :set_default_timezone

  scope :marketable, -> { where(marketing_opted_out_at: nil) }

  normalizes :email, with: -> { _1.strip.downcase }

  before_validation if: :email_changed?, on: :update do
    self.verified = false
    self.email_confirmed_at = nil
  end

  after_update if: :password_digest_previously_changed? do
    sessions.where.not(id: Current.session).delete_all
  end

  after_update if: :email_previously_changed? do
    events.create! action: "email_verification_requested"
  end

  after_update if: :password_digest_previously_changed? do
    events.create! action: "password_changed"
  end

  after_update if: [ :verified_previously_changed?, :verified? ] do
    events.create! action: "email_verified"
  end

  # Issues open for answers in the clubs the user is an active member of.
  def open_issues
    Issue.in_progress
         .joins(:club).merge(Club.active)
         .where(club_id: members.active.select(:club_id))
         .includes(:club)
         .order(:deliver_at)
  end

  # Open issues that still wait for a real answer from the user, without the ones they
  # sit out (IssueSkip).
  def issues_awaiting_answer
    answered_issue_ids = IssueQuestion.joins(:answers)
                                      .merge(Answer.answered.where(member_id: members.active.select(:id)))
                                      .select(:issue_id)
    open_issues.where.not(id: answered_issue_ids).where.not(id: IssueSkip.for_user(self).select(:issue_id))
  end

  def membership(club)
    members.find_by(club: club)
  end

  def member_of?(club)
    members.active.exists?(club: club)
  end

  def owner_of?(club)
    members.exists?(club: club, role: :owner)
  end

  def admin_of?(club)
    members.exists?(club: club, role: :admin)
  end

  def can_manage?(club)
    owner_of?(club) || admin_of?(club)
  end

  def self.find_unique_username(username)
    taken_usernames = User
                        .where("username LIKE ?", "#{username}%")
                        .pluck(:username)

    # username if it's free
    return username if ! taken_usernames.include?(username)

    count = 2
    while true
      # username_2, username_3...
      new_username = "#{username}_#{count}"
      return new_username if ! taken_usernames.include?(new_username)
      count += 1
    end
  end

  def self.generate_username(fullname)
    ActiveSupport::Inflector.transliterate(fullname) # change ñ => n
                            .split("@")
                            .first
                            .downcase              # only lower case
                            .strip                 # remove spaces around the string
                            .gsub(/[^a-z]/, "_")   # any character that is not a letter or a number will be _
                            .gsub(/\A_+/, "")      # remove underscores at the beginning
                            .gsub(/_+\Z/, "")      # remove underscores at the end
                            .gsub(/_+/, "_")       # maximum an underscore in a row
  end

  def self.create_user(params)
    username = generate_username(params.fetch(:name))
    username = find_unique_username(username)
    user = User.create(params.merge(username: username))
    if user.errors.details[:username].any? { |h| h[:error] == :taken }
      # a faster thread took our username, try again!
      create_user(params)
    else
      user
    end
  end

  # Platform admins are listed in the ADMIN_EMAILS env var (comma-separated).
  # Read on every call so a changed env takes effect without a reboot.
  def self.admin_emails
    ENV.fetch("ADMIN_EMAILS", "").split(",").map { |e| e.strip.downcase }.reject(&:blank?)
  end

  def admin_email?
    self.class.admin_emails.include?(email.to_s.downcase)
  end

  # Signup does not prove email ownership, so admin access also needs an email
  # confirmed through the token link.
  def admin?
    admin_email? && email_confirmed_at.present?
  end

  # Clubs this user owns, paused ones included (ClubLimits counts them).
  def owned_clubs
    Club.where(id: members.where(role: :owner).select(:club_id))
  end

  def proven_clubs?
    Club.where(id: members.active.where(role: [ :owner, :admin ]).select(:club_id)).any?(&:proven?)
  end

  # Joins the clubs they asked to join from an invite link (JoinRequest): pending, and
  # nobody invited them. Only while the emailed link lasts. Returns those clubs.
  def accept_join_requests!
    requests = members.pending.where(invited_by_id: nil, created_at: 7.days.ago..).includes(:club).to_a
    requests.each(&:accept_invitation)
    requests.map(&:club)
  end

  # For home's "Got another group?" tip.
  def ready_to_start_a_club?
    return false if owned_clubs.exists?

    Answer.answered.where(member_id: members.active.select(:id)).joins(:issue_question)
          .distinct.count("issue_questions.issue_id") >= START_CLUB_AFTER
  end

  def can_create_club?
    owned_clubs.count < ClubLimits.allowance(self)
  end

  def invites_held?
    invites_held_at.present?
  end

  # How recently a member must have opened the app for a push to stand in for an email.
  PUSH_REACH = 30.days

  # True when a push can reach this user instead of an email (Notifier): push is on,
  # a device took nudges, and they opened the app in the last 30 days. Web Push can't
  # say whether a phone showed a push, so recent use is the best proof the device still
  # gets them. Turning nudges off deletes the device, and emails come back on their own.
  def reachable_by_push?
    PushSubscription.enabled? && app_last_opened_at.present? && app_last_opened_at.after?(PUSH_REACH.ago) &&
      push_subscriptions.exists?
  end

  # True once the member opened the installed app. Safari can't see the app on iOS,
  # so the app reports in (AppHandoffsController#claim).
  def uses_app?
    app_last_opened_at.present?
  end

  def opened_app!
    return if app_last_opened_at&.after?(1.hour.ago)

    update_column(:app_last_opened_at, Time.current)
  end

  def marketing_opted_out?
    marketing_opted_out_at.present?
  end

  def weekly_note_opted_out?
    weekly_note_opted_out_at.present?
  end

  def tip_dismissed?(tip)
    dismissed_tips.include?(tip.to_s)
  end

  def dismiss_tip!(tip)
    raise ArgumentError, "unknown tip #{tip}" unless tip.to_s.in?(TIPS)
    return if tip_dismissed?(tip)

    update!(dismissed_tips: dismissed_tips + [ tip.to_s ])
  end

  # Small choices live in `preferences` (JSON). Each one also keeps when it was last set
  # and how often it changed, so `bin/rails preferences:report` can say which members
  # prefer. Nothing set means the default.
  def photo_layout
    preferences["photo_layout"].presence_in(PHOTO_LAYOUTS) || PHOTO_LAYOUTS.first
  end

  def photo_layout_chosen?
    preferences["photo_layout"].present?
  end

  def choose_photo_layout!(layout)
    layout = layout.to_s
    raise ArgumentError, "unknown photo layout #{layout}" unless layout.in?(PHOTO_LAYOUTS)
    return if layout == photo_layout && photo_layout_chosen?

    switches = preferences["photo_layout_switches"].to_i
    switches += 1 unless layout == photo_layout
    update!(preferences: preferences.merge(
      "photo_layout" => layout,
      "photo_layout_switches" => switches,
      "photo_layout_set_at" => Time.current.iso8601
    ))
  end

  # The first letter on the account menu.
  def initial
    (name.presence || email).to_s.strip.first.to_s.upcase
  end


  # Most people never pick a zone, so UTC (the default) means "not known yet".
  def timezone_known?
    timezone.present? && timezone != UNSET_TIMEZONE
  end

  # Saves the zone the browser reports, an IANA name like "America/New_York", unless
  # the user already has one. Returns true when it saved.
  def adopt_browser_timezone(iana_name)
    return false if timezone_known?

    # Several names share a zone ("Osaka", "Sapporo", "Tokyo"). Prefer the city's own.
    names = ActiveSupport::TimeZone::MAPPING.select { |_, iana| iana == iana_name.to_s }.keys
    name = names.find { |n| iana_name.to_s.end_with?("/#{n.tr(' ', '_')}") } || names.first
    return false if name.blank? || name == UNSET_TIMEZONE

    update(timezone: name)
  end

  private

  def downcase_email
    self.email = email.downcase
  end

  def downcase_username
    self.username = username.downcase
  end

  def generate_username
    name ||= email
    self.username = User.find_unique_username(User.generate_username(name))
  end

  def set_default_timezone
    self.timezone ||= UNSET_TIMEZONE
  end
end
