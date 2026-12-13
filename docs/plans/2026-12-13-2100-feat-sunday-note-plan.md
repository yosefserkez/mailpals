# The Sunday note: one weekly email across all your clubs

Date: 2026-12-13
Status: built (with the paced nudges PR)

## Goal

Members in several clubs get a reminder email for each issue, each on that club's own schedule. That's a lot of inbox. One calm email on Sunday evening covers the week across every club. It says what goes out this week, what's still open, and what went out last week. The scheduled reminders that it replaces stop.

Email stays scheduled and simple. Nudges handle the moment-to-moment (see `2026-12-13-1900-feat-paced-nudges-plan.md`).

## What it says

Subject: `🗓️ Your week in MailPals`

> Hello Pat,
>
> Here's your week.
>
> **📬 Going out this week**
> - **Book Club** · Issue #12 · Thursday · 3 questions to answer → Answer
> - **Family** · Issue #4 · Saturday · ✓ answered
>
> **✏️ Still open**
> - **Cousins** · Issue #2 · Sunday, December 27 · 2 questions to answer → Answer
>
> **📖 Out last week**
> - **Book Club** · Issue #11 → Read it
>
> Even a short answer counts.
>
> [ Answer now ]  (the soonest issue that still waits for you)

- Each "Answer" is a no-sign-in answer link (`AnswerLink`), like the reminder's. Each "Read it" opens the issue page.
- Announcements count only for club admins, as in Up next.
- An issue that isn't open yet but goes out this week reads "opens Tuesday".
- "Out last week" lists real newsletters only. An empty issue (no answers) isn't a newsletter.
- Dates use the member's zone (`email_date`).

## Who gets it, and when

- Sunday at 18:00 in the member's zone: the user's zone, else their first active club's.
- `WeeklyNoteJob` runs hourly at :10. It finds users for whom it's Sunday 18:xx and who haven't had a note in 6 days (`users.weekly_note_sent_at`).
- Only when something waits for them: at least one open issue in an active club that they haven't really answered (`Answer.answered`). Nothing to answer means no email. Nobody gets an email that only says "all done".
- Not for users who turned it off.

## What it replaces

- Reminders keep only the last day (`⏰ Book Club: last day to answer`). The 1-month, 1-week and 3-day "new questions are open" reminders stop for anyone who gets the Sunday note. The newsletter already ends with the next issue's questions and an answer link, so members still hear when an issue opens.
- Members who turned the note off keep the old reminders.
- The last-day reminder is skipped when the Sunday note went out in the 12 hours before. The note already listed that issue.

### Email count, per member per month

| Member | Before | After |
|---|---|---|
| 1 weekly club | ~8 reminders | ~4 last-day + up to 4 notes |
| 3 weekly clubs | ~24 reminders | ~12 last-day + up to 4 notes |
| 1 monthly club | 3 reminders | 1 last-day + notes only in weeks with something open and unanswered |

Newsletters are unchanged. It saves the most for members in several clubs, which is where the overload was.

## The way out

- The footer reads "Rather not get this on Sundays? You can turn it off." (`weekly_note_unsubscribe` token, no expiry, like the marketing one).
- The link opens a page with a "Turn it off" button (a POST: a GET never changes state). It also sends `List-Unsubscribe` and `List-Unsubscribe-Post` for one-click unsubscribe in mail apps.
- The page has "Turn it back on" after.
- It's not a setting on the account page. The default is right for almost everyone.

## Nudges

No nudge for the note. It's a summary, not an event, and the planner already nudges one question at a time.

## Not in this plan

- Comments waiting on your reply. Each comment already sends its own email.
- Choosing the day or time.
- Folding the last-day reminder into a "last day" digest across clubs.

## Open questions

1. Is Sunday 18:00 right, or should it follow the member's own good hours?
2. Should the note also go out in quiet weeks, so the habit sticks?
