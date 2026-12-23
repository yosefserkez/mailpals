# Less pressure: sit one out, and one question is enough

## Why

Members told us that MailPals can feel like homework: they feel guilty when they open the
emails. The front page promises "Skip an issue and nothing happens", but no email or page
offers a way to skip. The only way out is to leave the club. The form also shows every
section at once, so one easy question looks like seven.

## What

1. **Sit this one out.** One tap says "not this time" for one issue. That member gets no more
   reminders, nudges, Sunday-note lines, Up next cards or badge count for it. They still get
   the newsletter. Nobody else sees it, admins included.
   - `IssueSkip` (`member`, `issue`, unique together). `Issue#sat_out_by?(member)`.
   - The link is in the reminder email, by each open issue in the Sunday note, and on the
     answer form (signed in and by answer link). It must work with no sign-in through the
     `AnswerLink` token: GET shows a page with one button, POST saves, DELETE undoes.
     A GET never changes state.
   - The page after it: "Done. You're sitting this one out. The newsletter still comes to you."
     with "Changed my mind".
   - A real answer always wins: saving one removes the skip.
   - `User#issues_awaiting_answer`, `UpNext`, `WeeklyNote`, `Issue#send_reminder_emails`
     and the reminder mailer's own last check all respect it. `NudgePlanner` follows from `UpNext`.
2. **One question is enough.** The answer form shows the first question. The rest sit in a
   `<details>`: "More, if you're in the mood". It starts open when anything inside has a saved
   answer, a draft or an error. Drafts, photos and the no-JavaScript form keep working. With one
   question in all, there's no fold.
3. **The reminder asks one thing.** It leads with the first question and one button. The other
   prompts become one quiet line ("And a few more, if you're in the mood."). "One line is plenty."
   The last-day reminder stops calling itself the last reminder.
4. **Copy.** No email or page says anyone is "waiting on your answers". Follow COPY.md: no guilt.
   Add "Never say that people are waiting for an answer" to COPY.md.

## Not doing

A permanent "just reading" setting, streaks, and showing owners who sat out.
