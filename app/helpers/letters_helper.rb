# Words for group letters (GroupLetter), shared by the pages and the emails.
module LettersHelper
  # Said wherever people write or join: the honoree reads all of it (HonoreeLetter).
  def letter_audience(club)
    "Everything you write goes to #{club.honoree_name}, and the group reads it too."
  end

  # The heading on an invite link's page.
  def join_title(club)
    club.one_off? ? "Write to #{club.honoree_name} together" : "Join #{club.title}"
  end

  # "From Ana, Ben and Cy, with 3 photos."
  def letter_summary(names, photo_count)
    photos = photo_count.positive? ? ", with #{pluralize(photo_count, "photo")}" : ""
    "From #{names.to_sentence(last_word_connector: " and ")}#{photos}."
  end

  # Why we didn't mail the honoree (HonoreeLetter#obstacle), and what the owner can do.
  def letter_not_sent_reason(reason, name)
    case reason
    when :no_address then "You didn't give us an address for #{name}, so this one is yours to deliver."
    when :too_few_writers then "MailPals emails someone new only when at least #{HonoreeLetter::MIN_WRITERS} people wrote to them, so this one is yours to deliver."
    when :nobody_wrote then "Nobody wrote in, so no letter went out."
    else "MailPals couldn't email #{name}, so this one is yours to deliver."
    end
  end

  # What the owner reads on the issue page once the letter is out.
  def letter_status(letter)
    club = letter.club
    if letter.sent?
      "The letter went to #{club.honoree_name} on #{club.honoree_sent_at.in_time_zone(club.timezone).strftime("%B %-d")}."
    elsif (reason = letter.obstacle)
      line = letter_not_sent_reason(reason, club.honoree_name)
      reason == :nobody_wrote ? line : "#{line} There's a copy in your inbox to forward."
    else
      "The letter is on its way to #{club.honoree_name}."
    end
  end
end
