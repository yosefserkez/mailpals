---
title: Answer From the Email - Plan
type: feat
date: 2026-12-09
topic: answer-from-email
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-brainstorm
execution: code
---

# Answer From the Email - Plan

## Goal Capsule

- **Objective:** More members of live clubs answer each issue, with no extra emails, no guilt and no new settings. The admin dashboard shows if this works.
- **Means:** A signed, state-checked answer link in the emails that already go out (KTD1, KTD2), plus a first-party event table and an engagement section on the admin dashboard (KTD5, KTD6).
- **Authority:** Product Contract Rs win on behavior. COPY.md wins on wording. KTDs win on mechanism. Units override neither. Platform-wide analytics beyond R13–R17 is not active scope (see How This Work Fits Together).
- **Execution profile:** One pull request. Units land as separate commits in dependency order.
- **Stop conditions:** Stop and report if the answer link can reach any page or action beyond R2, if a reminder or issue email can name a member the recipient has hidden or a member who did not answer, or if the change adds an email send.
- **Who finishes:** `ce-work` implements. LFG reviews, commits, pushes and opens the PR. The owner merges. A push to `main` deploys and runs the migration.
- **Open blockers:** None.

---

## Product Contract

### Summary

The emails that already go out become the place to answer. Each reminder shows the issue's questions, the names of members who already answered, and a link that opens the answer form with no sign-in. Each issue email ends with the next issue's questions. The admin dashboard gets an engagement section that measures the change against a baseline from before launch.

### Problem Frame

In live clubs, 1–2 members carry the newsletter. Prod data from the last 180 days (taken 2026-12-09):

| Measure | Value |
|---|---|
| Issues sent / empty | 279 / 170 (most empty issues come from 6 dead clubs that the wind-down now covers) |
| Members who answer, in issues with at least one answer | 49.1% |
| Issues with answers that had only 1–2 answerers | 50 of 109 (46%) |
| Members in active clubs for the full 180 days who never answered | 72 of 118 (61%) |
| Plain members' first answers that came after the first reminder | 145 of 272 (53%) |

Reminders work, but each one is a bare "Answer now" link with the same subject every time. The member can't see the questions, so they can't tell that the question is easy. The link needs a session: with none, the member lands on `sign_in`, and the app has no magic link. The issue email, the email members read most, ends with only the next delivery date.

### Key Decisions

- **The share of active members who answer each issue is the success metric.** It measures the 1–2 carrier problem directly, and one heavy answerer can't inflate it. (session-settled: user-approved — chosen over total answers per issue, clubs that stay awake and monthly active answerers: it is the only one that tracks breadth.) Governs R13, R14.
- **When owner and quiet-member interests conflict, the quiet member wins.** Their answers are the metric. (session-settled: user-approved — chosen over owner-first: owners get value when more members answer.) Governs R6, R7.
- **Reminders keep their current schedule.** The data shows reminders bring in about half of member answers, so this work changes their content only. Governs R5.
- **A no-sign-in answer link comes before reply-by-email.** It removes most of the same friction with no inbound mail, no parsing and no spoof risk. (session-settled: user-approved — chosen over reply-by-email now, and over reply-by-email for one quick question: revisit only if link clicks rise but saves stay low.) Governs R1–R4.
- **Reminders show who answered by name, with no count.** The names show what the member gets for answering. A count or a list of who didn't answer would feel like a scoreboard. (session-settled: user-approved — chosen over a count and over no signal.) Governs R6.
- **Analytics live in our own database and on the admin dashboard.** This extends the existing live-query metrics. Members' private answers and email clicks don't go to a third party. PostHog and similar tools were the alternatives. Governs R13–R17.

### Requirements

**No-sign-in answer link**

- R1. Each reminder and issue-email answer link opens that member's answer form for that one issue with no sign-in, also when the member has no session.
- R2. The link only answers or edits that member's answers to that issue. It gives no access to any other page, club or account action.
- R3. The link stops working when the issue goes out, when the member leaves the club, or when the club pauses. A dead link explains what happened and offers sign-in.
- R4. Opening the link writes no answers. Only a save of the form writes answers, per the AGENTS.md GET rule.

**Reminders**

- R5. The reminder schedule and recipients stay as they are today: only active members who have not answered.
- R6. Each reminder lists the issue's questions in full and names the members who already answered. It shows no count and never names a member who has not answered. When nobody has answered yet, the email leaves the names line out.
- R7. The first reminder and the final reminder have different subjects and body copy. The final reminder says it is the last one for this issue. All copy follows COPY.md: no guilt and one joke at most.

**Issue email**

- R8. The issue email ends with the next issue's questions.
- R9. When the next issue is already open for answers, a no-sign-in answer link (R1) follows the questions.
- R10. When the next issue is not open yet, the email shows the questions and the date answers open, with no link.
- R11. When the club has no upcoming issue, the email shows no next-issue block.
- R12. "Made by" keeps all active members. It does not change to answerers only.

**Engagement analytics on the admin dashboard**

- R13. The admin dashboard shows, per week, the share of active members who answered each sent issue. Issues with no answers are counted in their own series, so dead clubs don't hide the change in live clubs.
- R14. The dashboard shows the share of issues with answers that had only 1–2 answerers.
- R15. The dashboard shows when first answers land compared with delivery: before the first reminder, after a reminder, in the last 24 hours, or after delivery.
- R16. The app records answer-link events: link opened, answer form saved from a link, dead link opened, and an answer link that ended on `sign_in`. The dashboard shows these counts per week.
- R17. The dashboard shows a list of thin clubs: active clubs where the last 6 sent issues had 1–2 answerers on average.

### Acceptance Examples

- AE1. **Covers R1, R3.** Given Ana has no session and her club's issue is open, when she clicks the reminder link, the answer form opens. Given that issue has gone out, when she clicks the same link, she sees that the issue went out and a sign-in link.
- AE2. **Covers R6.** Given Ben and Cara answered and Ana did not, Ana's reminder says Ben and Cara answered. It doesn't say "2 of 5" and doesn't name Dan, who also didn't answer.
- AE3. **Covers R9, R10.** Given a club whose next issue opens at this delivery (the default schedule), the issue email shows the next questions with a link. Given the owner set the next issue's `open_at` to 3 weeks after this delivery, it shows the questions and the open date, with no link.
- AE4. **Covers R16.** Given a member who is signed out clicks an old-style answer link that needs a session, the app records an answer link that ended on `sign_in`.

### Success Criteria

- The share of members who answer, in issues with at least one answer, rises above the dashboard's pre-launch baseline over the 8 weeks after launch. The hand-run figure was 49.1%.
- The share of issues with answers that have only 1–2 answerers drops below the dashboard's pre-launch baseline. The hand-run figure was 46%.
- Email volume per member per issue does not increase.
- Answer-link events (R16) show where members drop off, so the reply-by-email decision can rest on data.

### Scope Boundaries

**Deferred for later**

- Reply-by-email. Revisit if R16 shows link opens rise but saves stay low.
- A default quick question in each issue, for low-effort weeks.
- Club milestones inside the issue email (50th issue, club birthday), at club level only.
- A year-end or club-birthday recap email.
- Platform-wide analytics beyond R13–R17.

**Outside this product's identity**

- Personal streaks, and any loss-of-streak copy.
- Nudges based on reads or opens. The app can't measure reads, and the nudges are guilt-prone.
- SMS or WhatsApp delivery.
- Third-party product analytics that receive member data.
- More reminders, or owner controls to send extra nudges.

<!-- ce-section: work-relationships -->
### How This Work Fits Together

This plan covers easier answering and the analytics that measure it. The list below is the current understanding of later work, not a committed roadmap.

- Platform-wide analytics on the admin dashboard: signups to first club, invite acceptance, member retention and answers over time per club.
  - Depends on this plan's event recording (R16) and dashboard section.
  - Still to decide: which funnels matter most. Plan it after 4 weeks of R13–R17 data.
- Reply-by-email.
  - Depends on R16 data.
- Quick question default, milestones and the yearly recap.
  - Can proceed independently of this plan.

### Dependencies / Assumptions

- The wind-down from PR #99 is live. Its crickets, last-call and nap emails stay as they are.
- Assumption: a link that anyone with the email can use to answer as that member is acceptable for a private club newsletter. The wake link already works this way.


### Sources / Research

- `app/views/issue_mailer/reply_reminder.html.erb`: the current reminder, with no questions and a plain `club_issue_new_reply_url` link.
- `app/models/issue.rb` (`schedule_reminders`, `send_reminder_emails`): reminders at 1 month, 1 week, 3 days and 1 day before delivery, when each fits the open window.
- `app/controllers/application_controller.rb` (`authenticate`): a request with no session redirects to `sign_in`.
- `app/views/issue_mailer/deliver_issue.html.erb`: "Made by" and the next-issue date block.
- `app/controllers/club_wakeups_controller.rb` and the AGENTS.md token rule: the existing `generates_token_for` link pattern.
- `docs/plans/2026-12-09-0911-feat-platform-admin-dashboard-plan.md` KTD11 and `app/models/admin/metrics.rb`: live aggregate queries and inline SVG charts on the dashboard.
- `docs/plans/2026-12-09-1307-feat-inactive-club-wind-down-plan.md`: the wind-down this work follows.

Product Contract preservation: clarified, no scope change. R4 now says opening the link writes no answers, since R16 records an open event. AE3's second case uses an owner-set `open_at`, the only way R10 occurs. The Success Criteria compare against the dashboard's pre-launch baseline. The three deferred Outstanding Questions are resolved in KTD2, KTD3 and KTD8.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **The answer link is a signed message, not a session.** Sign `[member_id, issue_id]` with a purpose-scoped `Rails.application.message_verifier(:answer_link)`. A dedicated signed-out controller serves only that member's form for that issue. Signing the member in would grant the whole account and break R2. `generates_token_for` can't carry the issue id, because its block takes no argument. Implements the no-sign-in decision that governs R1–R4.
- KTD2. **Validity is checked against live state, not a timer.** The link has no `expires_in`. Each request checks that the member exists and is active, the issue belongs to the member's club, the club is active, and the issue is unsent. A rescheduled `deliver_at` therefore can't kill a link early. A pause deletes unsent issues, a leave deletes the member, and delivery sets `sent_at`, so each R3 case fails the check. One link format serves signed-in and signed-out members alike. Governs R1, R3.
- KTD3. **Answer saves go through one shared object.** Move the body of `AnswersController#create` (find-or-initialize per issue question, image attach, own-photo purge, one transaction) into a small PORO, for example `AnswerSubmission`. `AnswersController` and the new answer-link controller both call it, so the two paths can't drift. Governs R1, R4.
- KTD4. **Reminders know if they are the last one.** `IssueReminderJob` already receives `interval` but drops it. Pass it through `send_reminder_emails` to the mailer. A reminder with `interval <= 1.day` uses the final copy. The 1-day reminder fits whenever any larger one fits, so it is always the last one sent. Jobs already in Solid Queue carry `interval`, so the deploy needs no backfill. The mailer's `final:` keyword defaults to `false`, so mail jobs queued before deploy still render. Governs R5, R7.
- KTD5. **One generic first-party event table.** `analytics_events` holds `name`, nullable `user_id`, `member_id`, `club_id` and `issue_id`, and `created_at`, indexed on `[name, created_at]`. It is generic so the platform-analytics follow-up reuses it. The existing `Event` model stays for auth events only. Ahoy was the alternative and was rejected: it adds visit and cookie tracking that 4 server-side events don't need. Recording rescues database errors and reports them through `Rails.error.report`, so a failed insert never blocks an answer. Implements the first-party analytics decision that governs R13–R17.
- KTD6. **Engagement metrics are live queries in a new `Admin::Engagement`.** This follows the KTD11 precedent in `docs/plans/2026-12-09-0911-feat-platform-admin-dashboard-plan.md`: live SQL, no snapshots, no caching. A real answer has non-blank content or an attached image, which matches `Answer#unanswered?`. An issue's members are those with `activated_at <= sent_at`. Weekly buckets cover the dashboard's existing 30/90/365-day window. A `LAUNCHED_ON` date splits a pre-launch baseline (the 180 days before it) from the weekly series, computed with the same query, so the Success Criteria compare like with like. Governs R13–R15, R17, Success Criteria.
- KTD7. **Names in a reminder come from `visible_members`.** Answerers are filtered through `club.visible_members(member)`, as `deliver_issue` already does. The email lists every visible answerer, with no count. Governs R6.
- KTD8. **Event volume needs no cleanup job yet.** The 4 events add at most a few hundred rows a week at current volume. Revisit when the table passes about 100k rows.

### High-Level Technical Design

```mermaid
flowchart TB
  R[Reminder email] -->|answer link| L[Answer-link controller]
  D[Issue email, next-issue block] -->|answer link when next issue is open| L
  L -->|valid: GET shows form| F[Shared answer form]
  F -->|POST| S[AnswerSubmission]
  A[AnswersController, signed in] --> S
  L -->|invalid| U[Dead-link page with sign-in]
  L --> E[(analytics_events)]
  W[authenticate redirect from a reply path] --> E
  E --> M[Admin::Engagement]
  DB[(answers, issues, members)] --> M
  M --> X[Admin dashboard engagement section]
```

Link states, checked on every request (KTD2):

| Check | Fails when | Result |
|---|---|---|
| Signature valid, purpose `answer_link` | Tampered or wrong purpose | Dead-link page, `answer_link_dead` |
| Member found and active | Member left or never accepted | Dead-link page |
| Issue found, same club as member | Issue deleted, for example by a pause | Dead-link page |
| Club active | Club paused | Dead-link page |
| Issue unsent | Issue went out | Dead-link page that says the issue went out |
| All pass | n/a | Form opens, `answer_link_opened` |

### Assumptions

- Mail scanners open links, so `answer_link_opened` counts more than people do. The dashboard labels opens as including scanners, and saves are the real signal.
- "Active members at send" counts current members with `activated_at <= sent_at`. Members who left are gone from the table, so older weeks can count slightly fewer members than they had.
- `Club#generate_issues` opens each next issue at the previous issue's `deliver_at`. R9 (link) is the normal case, and R10 (open date) applies only when an owner sets a later `open_at`.
- The next-issue block uses the next unsent issue in `deliver_at` order. `Club#upcoming_issue` has no order, so the block does not use it.
- An owner can still edit the next issue's questions after the preview goes out. The preview shows the questions as they stand at send time.

### Sequencing

U1 first, because U2 records events. U2 before U3 and U4, because both emails build its link. U5 can follow U1 at any point. Implement in the order U1, U2, U3, U4, U5.

---

## Implementation Units

### U1. Analytics event store

- **Goal:** A first-party place to record named events (KTD5).
- **Requirements:** R16. Foundation for R13–R17.
- **Dependencies:** None.
- **Files:** `db/migrate/<timestamp>_create_analytics_events.rb`, `db/schema.rb`, `app/models/analytics_event.rb`, `test/models/analytics_event_test.rb`
- **Approach:**
  1. Create the `analytics_events` table per KTD5. Foreign keys are nullable with no cascade, so deleting a member or issue doesn't fail on old events. Use plain integer columns with indexes, not `references` with `foreign_key: true`.
  2. Add `AnalyticsEvent.record(name, user: nil, member: nil, club: nil, issue: nil)` that fills `club` from `member` or `issue` when missing, validates `name` against a constant list, and rescues `ActiveRecord::ActiveRecordError` with `Rails.error.report`.
  3. Event names: `answer_link_opened`, `answer_link_saved`, `answer_link_dead`, `answer_sign_in_wall`.
- **Patterns to follow:** `app/models/sent_email.rb` for a simple log model. The AGENTS.md gotcha about restoring `db/cable_schema.rb`, `db/cache_schema.rb` and `db/queue_schema.rb` after `db:migrate`.
- **Test scenarios:**
  - Recording `answer_link_opened` with a member writes one row with that member's club id.
  - Recording an unknown name raises in test, so typos fail fast.
  - When the insert raises `ActiveRecord::ActiveRecordError` (use `stub_method`), `record` returns without raising and reports the error.
- **Verification:** The migration runs. Only `db/schema.rb` changes among the schema files.

### U2. No-sign-in answer link

- **Goal:** A link that opens one member's answer form for one issue with no session (KTD1, KTD2), saving through the shared object (KTD3).
- **Requirements:** R1–R4, R16. AE1, AE4.
- **Dependencies:** U1.
- **Files:** `app/models/answer_submission.rb`, `app/models/answer_link.rb`, `app/controllers/answer_links_controller.rb`, `app/controllers/answers_controller.rb`, `app/controllers/application_controller.rb`, `app/views/answer_links/show.html.erb`, `app/views/answer_links/unavailable.html.erb`, `app/views/answers/_form.html.erb`, `config/routes.rb`, `test/models/answer_submission_test.rb`, `test/models/answer_link_test.rb`, `test/integration/answer_links_test.rb`
- **Approach:**
  1. Extract `AnswerSubmission` from `AnswersController#create`. `AnswersController#create` calls it and keeps its redirect and confetti flash. One behavior changes on purpose: today `answer_params` permits `issue_question_id` inside each answer and `update!` writes it, so a crafted body moves an answer onto any question. `AnswerSubmission` takes the question only from the hash key through `issue.issue_questions.find(id)` and writes only `content` and `images`.
  2. `AnswerLink` builds the token for `(member, issue)` and resolves a token to `[member, issue]` or a failure reason (KTD2 table).
  3. Routes: `get "answer/:token"` and `post "answer/:token"`, outside the `clubs` resource.
  4. `AnswerLinksController` skips `authenticate`. GET resolves the token and renders the form with the `issue` layout, or `unavailable` with status 422. GET writes only the analytics event, never answers (R4). POST saves through `AnswerSubmission`, records `answer_link_saved`, and redirects to the same GET with "Answers saved." and the confetti flash.
  5. `_form` takes a `url:` local that defaults to the current `club_issue_answers_path`.
  7. In `ApplicationController#authenticate`, when the redirect comes from a `new_reply` or `edit_reply` path, record `answer_sign_in_wall` with the issue id from the path params (AE4).
  8. The dead-link page follows COPY.md. It says what happened, for example "This issue already went out.", and links to `sign_in`.
- **Patterns to follow:** `app/controllers/club_wakeups_controller.rb` for a signed-out token controller with an `unavailable` view. `test/integration/club_wakeups_test.rb` for its tests. The AGENTS.md GET rule.
- **Test scenarios:**
  - Covers AE1. Signed out, a valid link for an open issue renders the form for that member.
  - Signed out, POST with answers saves them for the link's member and issue and redirects to the link with "Answers saved."
  - A member who already answered opens the link and sees their saved answers in the form.
  - GET writes no `Answer` rows.
  - Covers AE1. After the issue is marked sent, GET renders the dead-link page with 422 and a sign-in link.
  - The link is dead after the member is destroyed, after the club pauses, and when the member's `activated_at` is nil.
  - A tampered token and a token signed for another purpose both render the dead-link page.
  - A link for member A can't save answers for member B or for another issue. A POST with `answers[<own question id>][issue_question_id]=<other issue's question id>` leaves the answer on the link's issue and writes no rows on the other issue.
  - The same crafted body through signed-in `AnswersController#create` also stays on its own issue.
  - POST with an image attaches it. Photo purge only touches that member's own answers in that issue.
  - GET records `answer_link_opened`, POST records `answer_link_saved`, and a dead link records `answer_link_dead`.
  - Covers AE4. A signed-out request to `new_reply` redirects to `sign_in` and records `answer_sign_in_wall` for that issue.
  - `AnswersController#create` still saves and redirects as before. The existing `test/integration/issues_and_answers_test.rb` passes unchanged.
- **Verification:** A signed-out browser opens the link, saves, and sees the confirmation. A sent issue's link shows the dead-link page.

### U3. Reminders with questions, names and final copy

- **Goal:** Each reminder carries the questions, the names of answerers and the answer link, with distinct first and final copy.
- **Requirements:** R5–R7. AE2.
- **Dependencies:** U2.
- **Files:** `app/models/issue.rb`, `app/jobs/issue_reminder_job.rb`, `app/mailers/issue_mailer.rb`, `app/views/issue_mailer/reply_reminder.html.erb`, `app/views/issue_mailer/_questions.html.erb`, `test/mailers/previews/reply_reminder_mailer_preview.rb`, `test/mailers/issue_mailer_test.rb`, `test/models/issue_test.rb`
- **Approach:**
  1. Pass `interval` from `IssueReminderJob` to `Issue#send_reminder_emails(interval = nil)` to `IssueMailer.reply_reminder(member, issue, final: false)` (KTD4). Keep the schedule and recipient rule unchanged (R5).
  2. Answerers: members with a real answer on this issue, filtered by `club.visible_members(member)`, excluding the recipient. Render every name as a sentence (KTD7). Leave the line out when the list is empty.
  3. A shared `_questions` partial lists the issue's prompts from `sections_questions_answers(member)`, which already drops admin-only sections for plain members. The `questions` section shows each prompt. Other sections show their title and description.
  4. The "Answer now" button uses the U2 link.
  5. Subjects follow COPY.md, with emoji, then club name, then the hook. Directional copy: first "✏️ Book Club: new questions are open". Final "⏰ Book Club: last day to answer", with a body that says this is the last reminder for this issue. Exact wording is the implementer's, checked against the COPY.md checklist.
  6. Keep the existing "Answer by" line, and add the unsubscribe line if the reminder lacks one, per AGENTS.md.
- **Patterns to follow:** `deliver_issue.html.erb` for email markup that premailer inlines. `test/mailers/previews/club_activity_mailer_preview.rb` for preview variants.
- **Test scenarios:**
  - Covers AE2. Ben and Cara answered and Ana and Dan did not: Ana's reminder names Ben and Cara, has no digits in the names line, and doesn't contain "Dan".
  - A member that Ana hides is not named in Ana's reminder even when they answered.
  - Five answerers: the email names all five.
  - Nobody answered yet: the email has no names line.
  - A member with only blank answer rows counts as not answered and is not named.
  - The reminder lists every question prompt of the issue and the answer link URL.
  - A plain member's reminder leaves out admin-only sections. An owner's reminder includes them.
  - `final: true` gives the final subject and last-reminder copy. `final: false` gives the first subject.
  - `IssueReminderJob` with `1.day` sends final copy. With `3.days` it sends first copy.
  - Members who already answered get no reminder (existing behavior holds).
- **Verification:** The mailer previews show the first and final variants with questions, names and the link.

### U4. Next issue's questions in the issue email

- **Goal:** The issue email ends with the next issue's questions and, when that issue is open, its answer link.
- **Requirements:** R8–R12. AE3.
- **Dependencies:** U2, U3 (reuses `_questions`).
- **Files:** `app/mailers/issue_mailer.rb`, `app/views/issue_mailer/deliver_issue.html.erb`, `app/views/issue_mailer/deliver_issue.text.erb`, `test/mailers/previews/issue_mailer_preview.rb`, `test/mailers/issue_mailer_test.rb`
- **Approach:**
  1. In `deliver_issue`, find the next issue: the club's next unsent issue by `deliver_at`, excluding the current one (see Assumptions).
  2. Open now (`open_at <= Time.current`): render `_questions` and the U2 link for that member and the next issue (R9).
  3. Not open yet: render `_questions` and "Answers open on <date>" in the member's timezone, with no link (R10).
  4. No next issue: no block (R11).
  5. This replaces the current "The next issue arrives on…" block. Mirror it in the text part.
  6. Leave "Made by" unchanged (R12).
- **Test scenarios:**
  - Covers AE3. The next issue is open: the email lists its prompts and contains an answer link that resolves to that member and the next issue.
  - Covers AE3. The next issue's `open_at` is set 3 weeks out: the email lists its prompts and the open date, and has no answer link.
  - The club has no unsent issue after this one: the email has no next-issue block.
  - The text part contains the next prompts in both open and not-open cases.
  - "Made by" still lists all active members, including ones who did not answer.
- **Verification:** The mailer preview shows both block variants.

### U5. Engagement section on the admin dashboard

- **Goal:** The admin dashboard shows the success metric, the carrier share, answer timing, link events and thin clubs.
- **Requirements:** R13–R17. Success Criteria.
- **Dependencies:** U1.
- **Files:** `app/models/admin/engagement.rb`, `app/controllers/admin/dashboard_controller.rb`, `app/views/admin/dashboard/show.html.erb`, `app/views/admin/dashboard/_engagement.html.erb`, `test/models/admin/engagement_test.rb`, `test/controllers/admin/dashboard_controller_test.rb`
- **Approach:**
  1. `Admin::Engagement.new(window:, now:)` uses the same window rules as `Admin::Metrics` (KTD6).
  2. `answer_rate_weekly`: per week of `sent_at`, the share of members who answered across sent issues with at least one real answer, as a whole percent (R13).
  3. `empty_issues_weekly`: per week, the count of sent issues with no real answers (R13).
  4. `thin_share_weekly`: per week, the share of issues with answers that had 1–2 answerers (R14).
  5. `answer_timing`: first real answer per member per issue, bucketed against that issue's own first-reminder time (R15). The first reminder is `deliver_at` minus the largest interval in `[1.month, 1.week, 3.days, 1.day]` with `deliver_at - interval >= open_at + 1.day`, the rule in `Issue#schedule_reminders`. Buckets, checked in this order: after delivery; last 24 hours; after a reminder; before the first reminder. An issue with no fitting interval has only the first two. Use the window.
  6. `baseline`: answer rate and thin share for the 180 days before `LAUNCHED_ON`, with the same queries (KTD6). Show it beside the weekly series.
  7. `link_events_weekly`: per week, counts of the 4 event names (R16). Label opens as including mail scanners.
  8. `thin_clubs`: active clubs whose last 6 sent issues average 1–2 answerers, with member count and average, linking to `admin_club_path` (R17).
  9. Render weekly series with the existing `admin/shared/bar_chart` partial, and timing, events and thin clubs as tables.
- **Patterns to follow:** `app/models/admin/metrics.rb` (window and zero-fill) and `test/models/admin/metrics_test.rb`.
- **Test scenarios:**
  - An issue with 4 members and 2 real answerers in week W gives 50 for W.
  - An issue with only blank answer rows counts in `empty_issues_weekly`, not in the answer rate.
  - An answer with only an image counts as real.
  - A member activated after `sent_at` is not counted for that issue.
  - Two issues with answers in a week, one with 1 answerer and one with 3: `thin_share_weekly` gives 50.
  - A biweekly issue (opened 14 days before delivery): a first answer 10 days out is before the first reminder, one 5 days out is after a reminder, one 2 hours out is in the last 24 hours, and one 2 hours after delivery is after delivery.
  - The baseline counts only issues sent in the 180 days before `LAUNCHED_ON`.
  - Events outside the window are excluded, and weeks with none are zero-filled.
  - A club whose last 6 issues average 1.5 answerers is in `thin_clubs`. A paused club is not.
  - The dashboard renders the engagement section for an admin. A non-admin is still redirected.
- **Verification:** The dashboard shows the section with data from fixtures. The numbers match a hand count in the test.

---

## Verification Contract

| Gate | Command | Applies to |
|---|---|---|
| Unit and integration tests for touched files | `bin/rails test test/models/analytics_event_test.rb test/models/answer_submission_test.rb test/models/answer_link_test.rb test/integration/answer_links_test.rb test/mailers/issue_mailer_test.rb test/models/issue_test.rb test/models/admin/engagement_test.rb test/controllers/admin/dashboard_controller_test.rb test/integration/issues_and_answers_test.rb test/integration/link_builder_guard_test.rb` | U1–U5 |
| Full suite and system tests | `bin/rails db:test:prepare test test:system` | Once, before commit |
| Lint | `bin/rubocop` | All |
| Security | `bin/brakeman --no-pager` | U2 (signed-out controller) |
| Mail previews | Open `/rails/mailers/` for the reminder and issue previews | U3, U4 |

Prefix commands with `mise exec ruby@4.0.10 --` when the shell's Ruby is not 4.0.10.

## Definition of Done

- Every R1–R17 is covered by a passing test or a checked mail preview.
- The full suite, system tests, rubocop and brakeman pass.
- No email send was added. `Issue#send_reminder_emails` and `send_delivery_emails` send to the same members as before.
- `AnswersController#create` behaves as before and uses `AnswerSubmission`.
- Only `db/schema.rb` changed among the schema files.
- Mail previews exist for the first reminder, the final reminder, and both next-issue variants.
- No abandoned-attempt code is left in the diff.

## Scope Boundaries (planning)

Considered and not built:

- Expiring answer links on a timer. KTD2 state checks already close every R3 case. Revisit if links leak outside clubs.
- Filtering mail-scanner opens. Saves carry the signal. Revisit if open counts drive a decision.
- An event cleanup job. See KTD8.
- IP throttling on the answer link. The signed token can't be guessed, and shared IPs and mail scanners would trip it. Revisit if abuse shows in logs.

### Deferred / Open Questions

- A forwarded issue email lets the reader open the next issue's form as that member, see their saved answers and change them before delivery. The owner accepted the answer-as-member risk in the brainstorm. This item adds the read-and-edit exposure for review in the PR.
