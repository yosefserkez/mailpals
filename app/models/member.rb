class Member < ApplicationRecord
  belongs_to :user
  belongs_to :club
  belongs_to :invited_by, class_name: "User", optional: true

  generates_token_for :club_unsubscribe, expires_in: 30.days do
    user_email
  end

  # No timer: a quarterly club can stay asleep for months. Any change to the club's pause
  # (a wake-up, a new pause, an admin suspension) changes these values and voids old links.
  generates_token_for :club_wake do
    [ club.paused_at&.to_i, club.paused_reason ]
  end

  has_many :answers, dependent: :destroy
  has_many :nudges, dependent: :delete_all
  has_many :issue_skips, dependent: :delete_all
  has_many :answer_drafts, dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :hidden_member_relations, class_name: "HiddenMember", foreign_key: "hider_id", dependent: :destroy
  has_many :hidden_by_relations, class_name: "HiddenMember", foreign_key: "hidden_id", dependent: :destroy
  has_many :hidden_members, through: :hidden_member_relations, source: :hidden
  accepts_nested_attributes_for :hidden_member_relations, allow_destroy: true, reject_if: :all_blank

  delegate :email, to: :user

  # TODO: Positional arguments should be used instead. Breaking change
  enum :role, { member: 0, admin: 1, owner: 2 }

  validates :user_id, uniqueness: { scope: :club_id, message: "is already in this club" }
  validate :ensure_one_owner, if: :role_changed?
  validates :display_name, length: { maximum: 50 }, safe_text: true, allow_blank: true, if: :will_save_change_to_display_name?
  validate :inviter_verified, on: :create, if: :invited_by
  validate :within_inviter_limit, on: :create, if: :invited_by
  validate :within_pending_limit, on: :create, unless: :active?
  validate :within_member_limit, on: :create
  validate :not_the_honoree, on: :create
  validate :within_unproven_pending_limit, on: :create, if: -> { invited_by && !active? }

  before_create :set_defaults

  attr_accessor :user_email

  scope :active, -> { where.not(activated_at: nil) }
  scope :pending, -> { where(activated_at: nil) }

  def name
    display_name
  end

  def first_name
    display_name.split.first
  end

  def admin?
    role == "admin"
  end

  def owner?
    role == "owner"
  end

  def can_manage?
    role == "owner" || role == "admin"
  end

  def last_owner?
    club.members.where(role: :owner).count == 1
  end

  def email
    user_email
  end

  def user_email
    user&.email
  end

  def accept_invitation
    self.activated_at = DateTime.current
    save!
  end

  def active?
    activated_at.present?
  end

  def status
    if active?
      "Active"
    else
      invitation_sent_at.present?
      "Invited"
    end
  end

  # The zone for times in this member's emails: their own, else the club's.
  def time_zone
    user.timezone_known? ? user.timezone : club.timezone
  end

  def hidden?(other_member)
    hidden_members.include?(other_member)
  end

  def can_see?(other_member)
    !hidden?(other_member) && (other_member.active? || self.can_manage?)
  end

  def hidden_member_ids=(ids)
    ids = ids.reject(&:blank?).map(&:to_i)
    self.hidden_member_relations = ids.map { |id| HiddenMember.new(hidden_id: id) }
  end

  private

  def set_defaults
    self.role ||= :member
    self.display_name ||= user.name
  end

  # The person a group letter is for never joins the group that writes it. Someone who
  # tries the invite link themselves isn't told why: it may be a surprise.
  def not_the_honoree
    return unless club&.one_off? && club.honoree_email.present? && user&.email == club.honoree_email

    errors.add(:base, invited_by ? "The letter is for #{club.honoree_name}, so they can't be in the group that writes it." :
                                   "You can't join this one. Ask whoever sent you the link.")
  end

  def inviter_verified
    errors.add(:base, "Verify your email address before you invite people.") unless invited_by.verified?
  end

  def within_inviter_limit
    limit = InviteLimits.max_per_inviter(invited_by)
    # Count the inviter's "member_invited" events, not member rows, so deleting a
    # pending member doesn't give the invite back.
    sent = invited_by.events.where(action: InviteLimits::INVITE_EVENT, created_at: InviteLimits::INVITER_WINDOW.ago..).count
    return if sent < limit

    errors.add(:base, "You can send #{limit} invitations per 24 hours. Try again later.")
  end

  def within_pending_limit
    return if club.nil? || club.members.pending.count < InviteLimits::MAX_PENDING_PER_CLUB

    errors.add(:base, "This club has #{InviteLimits::MAX_PENDING_PER_CLUB} open invitations. " \
                      "Wait for people to accept, or remove some, before you invite more.")
  end

  def within_member_limit
    return if club.nil? || club.new_record? || !club.full?

    errors.add(:base, "#{club.title} has #{club.member_cap} members, the most a club can have. " \
                      "Write to hi@mailpals.net if your club needs more room.")
  end

  # Until one of the inviter's clubs is proven, their open invitations across all their
  # clubs stay under InviteLimits::MAX_PENDING_UNPROVEN.
  def within_unproven_pending_limit
    limit = InviteLimits::MAX_PENDING_UNPROVEN
    return if Member.pending.where(invited_by: invited_by).count < limit
    return if invited_by.proven_clubs?

    errors.add(:base, "You have #{limit} invitations waiting to be accepted. Once people join " \
                      "and your club sends an issue, you can invite more.")
  end

  def ensure_one_owner
    if role_was == "owner" && role != "owner" && club.members.where(role: :owner).count == 1
      errors.add(:role, "can't change. The club needs at least one owner, so make someone else an owner first.")
    end
  end
end
