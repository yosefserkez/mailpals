# Group letters: everyone writes to one person, once

## Why

"Everyone writes to Grandma for her 80th." The person who plans it has a group, a date and a
reason to invite. It asks people to write once, so it's a light way to try MailPals. When it
goes well, the group is already there, and one tap turns it into a club.

## What

1. **A group letter is a club that runs once.** `clubs.one_off` (boolean, default false),
   `clubs.honoree_name`, `clubs.honoree_email` (optional). Members, invites, answers, drafts,
   photos, reminders and the issue page all work as they do for a club.
2. **Starting one:** `/letters/new`: who it's for, the occasion (birthday, retirement, wedding,
   get well, goodbye, just because), the day it goes out (3 to 60 days from now) and, if you like,
   their email address. It makes the club, titled "A letter for Ruth", with one issue: open now,
   out at 8:00 on that day in the club's zone. Two questions fit the occasion ("What's your
   favorite memory with Ruth?"), plus Photo Wall. The owner can edit them as usual. Then it goes
   to the members page to invite people. Same guards as a new club: verified email, `FormGuard`,
   throttle, `ClubLimits`.
3. **It never makes a second issue** (`generate_issues`) and a schedule change never moves it.
   Club settings hide the schedule. No crickets, last call or nap emails.
4. **On the day** every member gets the newsletter. The honoree gets the letter too, if there's an
   address: `LetterMailer`, all the answers and photos, no links into the club and no account.
   - We mail a stranger only when at least 2 different active members wrote something real.
   - Once, ever (`clubs.honoree_sent_at`), from "Ana and friends via MailPals", with Reply-To the
     owner. It says who set it up, and that it's a single email with nothing to unsubscribe from.
   - The honoree is never a member of the club, and the form refuses the owner's own address.
   - Without an address, or with too few writers, the owner is told how to share it themselves.
   - A failed job can run again without a second send.
5. **Afterwards: "Keep it going as a club."** On the issue page, for the owner. A POST sets
   `one_off` to false, which makes the next issue on the normal schedule. The honoree is not added.
6. **A public page, `/group-letter`,** for "group birthday letter" and "memory book by email"
   searches: what it is, a sample letter, how it works, one button. `SearchIndexable`, the sitemap,
   `llms.txt` and a link from the front page. "Write a group letter" also sits by "Create a club"
   at the bottom of home.

## Not doing

Printing, PDFs, payment, letters to more than one person, or repeating every year.
