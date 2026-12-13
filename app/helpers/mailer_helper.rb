module MailerHelper
  include TextFormattingHelper

  # A date as the member reads it. Pass Member#time_zone: a UTC date can be a day off.
  def email_date(time, zone, format = "%B %-d, %Y")
    time.in_time_zone(zone).strftime(format)
  end

  # "Friday, December 18 at 8:59 AM PST", in the member's zone.
  def email_time(time, zone)
    email_date(time, zone, "%A, %B %-d at %-l:%M %p %Z")
  end
end
