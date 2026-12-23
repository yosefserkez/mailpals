# The form behind "Write a group letter" (/letters/new): everyone writes to one person,
# once. It makes a club that runs once (clubs.one_off) with one issue, open now and out at
# 8:00 on the day, in the club's zone. Members, answers, photos and reminders then work as
# they do for any club. HonoreeLetter sends the letter to the person it's for.
class GroupLetter
  include ActiveModel::Model
  include ActiveModel::Attributes

  Occasion = Data.define(:label, :title, :questions)

  # %{name} is the person the letter is for. The owner can change the questions.
  OCCASIONS = {
    "birthday" => Occasion.new("Birthday", "Happy birthday",
      [ "What's your favorite memory with %{name}?", "What do you wish %{name} for the year ahead?" ]),
    "retirement" => Occasion.new("Retirement", "Happy retirement",
      [ "What's your best story about working with %{name}?", "What should %{name} do with all that free time?" ]),
    "wedding" => Occasion.new("Wedding", "Congratulations",
      [ "What's your favorite story about %{name}?", "What's your best advice for a long and happy marriage?" ]),
    "get_well" => Occasion.new("Get well", "Get well soon",
      [ "What would you like to tell %{name} right now?", "What's a memory with %{name} that always makes you smile?" ]),
    "goodbye" => Occasion.new("Goodbye", "Goodbye and good luck",
      [ "What will you miss most about %{name}?", "What's your favorite memory with %{name}?" ]),
    "just_because" => Occasion.new("Just because", "Just because",
      [ "What's your favorite memory with %{name}?", "What have you always wanted to tell %{name}?" ])
  }.freeze

  DAYS_AHEAD = (3..60)
  HOUR = 8
  SECTIONS = %w[questions photo_wall].freeze

  attribute :honoree_name, :string
  attribute :honoree_email, :string
  attribute :occasion, :string, default: "birthday"
  attribute :goes_out_on, :date
  attribute :timezone, :string
  attr_accessor :owner
  attr_reader :club

  validates :occasion, inclusion: { in: OCCASIONS.keys }
  validate :day_in_range
  validate :club_is_valid

  # Cleaned the same way as the columns they end up in.
  def honoree_name = Club.normalize_value_for(:honoree_name, super)
  def honoree_email = Club.normalize_value_for(:honoree_email, super)

  # Blank or unknown means the zone the owner's browser reported.
  def timezone
    super.presence_in(ActiveSupport::TimeZone.all.map(&:name)) || owner&.timezone.presence || Time.zone.name
  end

  def save
    return false unless valid?

    Club.transaction do
      @club = build_club
      @club.save!
      issue = @club.issues.create!(title: OCCASIONS[occasion].title, open_at: 1.minute.ago, deliver_at: goes_out_at, sections: SECTIONS)
      OCCASIONS[occasion].questions.each { |question| issue.issue_questions.create!(prompt: format(question, name: honoree_name)) }
    end
    true
  end

  def days
    today = Time.current.in_time_zone(timezone).to_date
    (today + DAYS_AHEAD.min)..(today + DAYS_AHEAD.max)
  end

  def goes_out_at
    goes_out_on.in_time_zone(timezone).change(hour: HOUR)
  end

  private

  def build_club
    club = Club.new(one_off: true, title: "A letter for #{honoree_name}", honoree_name: honoree_name, honoree_email: honoree_email,
                    timezone: timezone, sections: SECTIONS, show_stats: false)
    club.members.build(user: owner, role: :owner, activated_at: Time.current)
    club
  end

  def day_in_range
    return if goes_out_on && days.cover?(goes_out_on)

    errors.add(:goes_out_on, "must be #{DAYS_AHEAD.min} to #{DAYS_AHEAD.max} days from now")
  end

  # The club holds the rules for the name and the address. The title is made from the
  # name, so its errors would only say the same thing twice.
  def club_is_valid
    club = build_club
    return if club.valid?

    club.errors.each do |error|
      if error.attribute.in?(%i[honoree_name honoree_email])
        errors.add(error.attribute, error.message)
      elsif error.attribute != :title
        errors.add(:base, error.full_message)
      end
    end
  end
end
