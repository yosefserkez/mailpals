# Spam prevention: sensible defaults

## Why

Someone who has just signed up can start clubs and invite people by email. That's how
MailPals grows, and also how it gets used for spam: start many clubs, invite lists of
strangers, and our emails go to people who never asked for them. We want people who
build real, engaged clubs, and we want to know someone a little before they start their
tenth. Everything should happen by hand in the app, not by script.

What was already in place: a verified email before creating, inviting or joining; rate
limits on sign-up, club creation and invites; at most 25 pending invitations per club;
10 invites a day for accounts under a week old (50 after); an admin email when one
person or club sends more than 15 invites in an hour; and invitees must accept.

None of this should break an existing club or slow real growth: every limit is a default
an admin can lift, and nothing already in place is taken away.

## Limits

1. **25 people per club**, accepted and pending, the owner included
   (`InviteLimits::MAX_MEMBERS_PER_CLUB`, `Club#member_cap`, `Club#full?`). It applies to
   email invites and the invite link. Clubs already past it keep everyone, and their
   pending invitees can still accept. The Members page shows "18 of 25 people", and a
   full club says so and hides inviting. An admin can raise it for one club
   (`clubs.member_limit`).
2. **Clubs you can start: 3, then 10** (`ClubLimits`). A club is *proven*
   (`Club#proven?`) when at least 2 people besides the owner have joined and an issue went
   out with real answers from at least 2 people. One proven club (owned or run) raises
   the allowance to 10. Paused clubs count. At the limit, "Start a club" explains how to
   get more instead of showing the form (`clubs/limit`); past 10, people write to us and
   an admin sets `users.club_limit`. People who already own more keep their clubs.
3. **Open invitations: 25 across all your clubs until one is proven**
   (`InviteLimits::MAX_PENDING_UNPROVEN`).
4. **Invitations people ignore are held.** Once someone has 15 or more invitations at
   least a week old and fewer than 1 in 5 were accepted (`InviteLimits.hold?`), their new
   invitations are saved but not sent (`members.invitation_held_at`,
   `users.invites_held_at`). The inviter sees "Saved. This invitation goes out once we've
   had a quick look." We get an email (`AdminMailer#invites_held`), the admin overview
   shows a count, and the user's admin page lists the held invitations with "Release and
   send them" or "Delete held invitations". A release starts the count again
   (`users.invites_released_at`).

## Keeping it to people

- **Form guard** (`FormGuard`, `form_guard_fields`) on sign-up, new club and invite: a
  honeypot field people never see, and a signed "loaded at" time; a post without it, or
  back within 2 seconds, gets the form again with "That was quicker than we expected.
  Please try again." No third-party CAPTCHA. Cloudflare Turnstile stays in reserve.
- **Throwaway inboxes** are turned away at sign-up (`DisposableEmail`,
  `config/disposable_email_domains.txt`, a short list we add to as we see them).
- **No JSON API.** The scaffold's JSON responses for clubs, issues and issue questions,
  and their jbuilder views, are gone. The JSON the app's own JavaScript uses stays.
- Joining by link is rate limited too (20 an hour per person).

## Later

Charging to start a club, charging past a club size, or donations would also deter spam,
but each adds payments. Not now. These limits are the place to hook that in.
