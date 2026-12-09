---
title: Inactive Club Wind-Down - Plan
type: feat
date: 2026-12-09
topic: inactive-club-wind-down
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-brainstorm
execution: code
---

# Inactive Club Wind-Down - Plan

## Goal Capsule

- **Objective:** Members of a quiet club get one honest, playful note instead of an empty newsletter, a clear countdown before the club stops, and a one-click way to bring it back. Clubs that nobody answers stop using sends.
- **Means:** Track a countdown on each club, decide the step at issue delivery, and send new club-activity emails in place of the empty newsletter (KTD2, KTD3).
- **Authority:** Product Contract Rs win on behavior. KTDs win on mechanism. Units override neither. This plan covers only the wind-down of inactive clubs. The other engagement areas in "How This Work Fits Together" are not active scope.
- **Execution profile:** One pull request. Units land as separate commits in dependency order.
- **Stop conditions:** Stop and report if the current issue can be destroyed by the auto-pause, if a member wake-up can undo an owner or admin pause, or if a club with any real answer gets a notice instead of its newsletter.
- **Who finishes:** `ce-work` implements. LFG reviews, commits, pushes and opens the PR. The owner merges and deploys; the migration runs on deploy.
- **Open blockers:** None.
- **Product Contract preservation:** Restructured, no scope change: Summary, R1, R2, R3 and AE6 clarified to match R4, R8 and KTD1. The two deferred Outstanding Questions were removed; KTD6 and KTD8 answer them.

---

## Product Contract

### Summary

An issue with zero answers no longer goes out as an empty newsletter. Members get a short "nobody answered" email instead, with a countdown and a link to the next open issue. Weekly and slower clubs get one on every empty issue; daily clubs get only the first one and the last call. After 3 empty issues in a row and at least 14 days of silence, the club pauses itself and tells everyone. Any member can wake an auto-paused club with one click.

### Problem Frame

A quiet club still runs a full email cycle every period. Each member who has not answered gets up to 4 reminders, and then every member gets a newsletter with nothing in it. Nobody reads these, so they waste sends, hurt sender reputation and make the product feel abandoned. The owner gets no signal that the club went quiet or what to do about it. The only exit today is a manual "Pause Club" button that nobody presses on a club they have forgotten.

### Key Decisions

- **Inactivity is counted in empty issues, not days.** Frequencies run from daily to yearly, so a day-based window fits only some clubs. (session-settled: user-directed — chosen over days without an answer, a participation-rate threshold, and automatic frequency step-down: a count gives every frequency the same number of chances.) Governs R1, R5.
- **The 14-day floor protects daily clubs.** Without it, a daily club pauses after 3 quiet days. (session-settled: user-approved — chosen over 3 flat, 2 flat and 4 flat.) Governs R5.
- **Every member gets every warning step.** The people who can revive the club are the ones who must hear it. (session-settled: user-directed — chosen over owner-only and owner-first-then-all.) Governs R3, R4.
- **Daily clubs skip the notices between the first and the last.** Every member, every step, plus the 14-day floor would send a daily club about 14 notices. (session-settled: user-approved — chosen over a notice on every empty issue: it cuts sends to a club that is already quiet.) Governs R4.
- **Any member can wake an auto-paused club.** The one person who still cares should not need the owner. (session-settled: user-directed — chosen over owner-only wake-up and member-asks-owner-decides.) Governs R9, R10.
- **The pause reason is recorded.** Owner pauses, admin abuse suspensions and auto-pauses all use the same inactive state today. Member wake-up must never undo an owner's choice or an admin suspension. Governs R7, R9.
- **Every club starts at zero at launch.** No surprise mass-pause on deploy. (session-settled: user-directed — chosen over a one-time "last call" for clubs past the threshold, and over an immediate pause: every club gets the full countdown.) Governs R13.
- **No new owner settings.** Owners cannot opt out of auto-pause. This keeps the product free of feature sprawl. Governs R5.

### Actors

- A1. Member: an active member of the club. Answers questions, gets the notices, can wake an auto-paused club.
- A2. Owner or manager: a member who can manage the club. Gets the same notices plus suggested fixes.
- A3. Platform admin: uses the admin console. Can suspend clubs for abuse.

### Requirements

**Empty issues**

- R1. An issue is empty when it reaches its delivery time with no answer that has content or images, from any member. One real answer from one member means the issue is not empty, and the countdown resets to zero.
- R2. An empty issue never goes out as a newsletter. Each member gets the step's notice email (R3–R6), the nap email (R8) on the pause step, or nothing on steps that R4 skips.
- R3. Each notice goes to every active member. It says that nobody answered, how many more empty issues the club can have before the pause (counting the 14-day floor in R5), and links to the next open issue.
- R4. A notice goes out on the first empty issue and on the "last call" issue (the one just before the pause point). Empty issues between them send nothing. For weekly and slower clubs, no issue falls between them, so every empty issue sends a notice.
- R5. The club auto-pauses on the first empty issue that is at least the 3rd in a row and falls at least 14 days after the first empty issue in the run.
- R6. Owners and managers get an extra block in each notice with fixes and links: slow the frequency, ask fewer questions, swap questions, invite someone new.

**Pause and wake-up**

- R7. Every pause records its reason: owner, admin or inactivity. An existing inactive club with no recorded reason counts as an owner pause.
- R8. On auto-pause, every active member gets one "taking a nap" email instead of the empty newsletter. It says why the club paused and how to wake it.
- R9. The nap email has a one-click wake-up link for every active member. The link works only while the club is paused for inactivity.
- R10. Wake-up makes the club active again, starts new issues and resets the countdown. The owner and managers get a short note that names who woke the club.
- R11. Owners and managers can still pause and activate from club settings, as today. An auto-paused club looks paused in settings, and Activate wakes it.
- R12. Reply reminders keep their current schedule during the countdown.

**Launch and visibility**

- R13. The countdown starts at zero for every club at launch. Only issues delivered after launch count toward R5.
- R14. The admin club list shows each paused club's pause reason.

**Voice**

- R15. All new emails match the voice of the MailPals update emails: first person, playful, emoji in headings, light self-deprecating puns. The tone is never guilt-trippy or corporate.

### Key Flows

```mermaid
stateDiagram-v2
  direction TB
  [*] --> Active
  Active --> Countdown: issue delivered with zero answers (notice sent)
  Countdown --> Active: any answer on an issue (newsletter sent, count reset)
  Countdown --> Countdown: more empty issues (last call sent before pause point)
  Countdown --> PausedInactivity: pause point reached (nap email sent)
  PausedInactivity --> Active: any member clicks wake-up, or manager activates
  Active --> PausedOwner: manager pauses in settings
  Active --> PausedAdmin: admin suspends
  PausedOwner --> Active: manager activates
  PausedAdmin --> Active: admin activates
```

- F1. Weekly club goes quiet and pauses
  - **Trigger:** A weekly issue reaches delivery with zero answers.
  - **Actors:** A1, A2
  - **Steps:** Empty #1 sends "crickets" to everyone, with 2 issues left. Empty #2 (day 7) sends "last call". Empty #3 (day 14) meets both the count and the floor, so the club pauses and everyone gets the nap email.
  - **Covered by:** R1–R6, R8
- F2. Member wakes the club
  - **Trigger:** A member clicks the wake-up link in the nap email.
  - **Actors:** A1, A2
  - **Steps:** The club becomes active and new issues start. Owner and managers get a note that names who woke it.
  - **Covered by:** R9, R10

### Acceptance Examples

- AE1. **Covers R1, R2.** Given a club with 6 members, when an issue reaches delivery with 1 answer, the newsletter goes out as today and the countdown resets.
- AE2. **Covers R4, R5.** Given a daily club, when issues 1–14 are all empty, only issue 1 sends a notice, issue 14 sends "last call", issues 2–13 send nothing, and issue 15 pauses the club.
- AE3. **Covers R5.** Given a monthly club, when 3 issues in a row are empty, the 3rd pauses the club, because more than 14 days have passed.
- AE4. **Covers R9, R7.** Given a club an admin suspended for abuse, when a member opens an old wake-up link, the club stays paused and the member sees that the club is not available to wake.
- AE5. **Covers R9, R7.** Given a club its owner paused in settings, no member wake-up link exists, and members get no email.
- AE6. **Covers R13.** Given a weekly club with 10 empty issues before launch, when the first issue after launch is empty, it sends the first notice with 2 issues left.

### Success Criteria

These are assumptions. The user did not set targets.

- Delivery and reminder emails to clubs with zero answers drop sharply in the first month after launch.
- Some of the warned clubs revive (an answer during the countdown or a wake-up after pause). Track the share in the admin console.
- Owner complaints about unexpected pauses stay near zero.

### Scope Boundaries

- Nudges for clubs with low but non-zero participation, for example 1 of 8 members answers.
- Reminder changes. Cutting reminders during the countdown would save the most sends, but this plan keeps them (R12).
- An owner setting to opt out of auto-pause, or to tune the threshold.
- Keeping hand-picked questions across a pause. Pause deletes queued issues today, and wake-up starts fresh.
- Automatic frequency step-down before the pause.

<!-- ce-section: work-relationships -->
### How This Work Fits Together

This plan covers the wind-down of inactive clubs only. The list below is the current understanding of the wider engagement work. It is not a committed roadmap.

- Nostalgic engagement: club streak line, anniversary issues that show old answers, year-end recap or printable zine. Can proceed independently of this plan. Shares the voice rule in R15.
- Reply by email: answer by replying to the issue email. No inbound email handling exists today. Can proceed independently. Would lower the answer friction that leads to empty issues.
- SMS / WhatsApp: notify-only texts or two-way replies. Still to decide. Needs phone number storage, A2P 10DLC and WhatsApp template approval, and conflicts with "we use email, no apps".
- Send hygiene: stop sends to hard-bouncing addresses, and stop reminders to members who never answer. Can proceed independently. Shares the goal of fewer wasted sends.

### Sources / Research

- `app/models/club.rb` `handle_active_change`: pause destroys unsent issues, activate regenerates them.
- `app/models/issue.rb` `deliver` and `send_delivery_emails`: delivery has no answer-count check. `schedule_reminders`: reminders at 1 month, 1 week, 3 days and 1 day before delivery.
- `app/views/admin_mailer/invite_abuse_alert.text.erb`: admins suspend abusive clubs with the same inactive flag.
- `app/models/admin/metrics.rb`: a nil `active` value already counts as paused.
- `app/views/broadcast_mailer/`: delivery path for the update emails whose voice R15 follows.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **An issue is empty when none of its enabled-section answers has content or images.** The answer form saves a row for every question, including blank ones, so a count of answer rows would treat a blank submit as real. Use the existing `Answer#unanswered?` meaning across `Issue#enabled_answers`. Covers R1.
- KTD2. **The countdown lives on the club, not in issue history.** Add four club columns: an empty-issue count (default 0), the time of the first empty issue in the run, the pause reason, and the pause time. Deriving the run from past issues would need a launch cutoff and a scan per delivery. With a 0 default, every club starts at zero on deploy, which satisfies R13 with no backfill. Covers R1, R5, R7, R13.
- KTD3. **The step is decided once, at delivery, from three facts.** The facts are the new count `n`, `t0`, and the next queued issue's delivery time. `t0` is the first empty issue's scheduled `deliver_at`, not the job's wall-clock time. Compare calendar dates in the club's timezone, so job lag and DST shifts cannot move the pause by one issue. Pause when `n >= 3` and this issue's delivery date is at least 14 days after `t0`'s date. Otherwise, send "last call" when the next issue would meet the pause rule. Otherwise, send the first notice when `n == 1`. Otherwise, send nothing. The "issues left" count in a notice is the number of further empty issues until the pause point under this rule, given the current schedule. A daily club's first notice says 14. Covers R3, R4, R5.
- KTD4. **`Issue#deliver` marks the issue sent and queues the next issue before it acts on the outcome.** Pause runs `issues.unsent.destroy_all` through `Club#handle_active_change`. If the current issue were still unsent, the pause would destroy it. The next issue must also exist so the notice can link to it. Covers R2, R3.
- KTD5. **The pause reason defaults to owner.** A model callback stamps `owner` when `active` turns false with no reason given. Auto-pause passes `inactivity`. Every admin save that leaves the club inactive sets `admin` and a new pause time, even when `active` was already false. Without that, an admin suspending an already auto-paused spam club would leave its wake links live. A nil reason on an inactive club reads as owner. Activating clears the reason, the pause time and the countdown. Covers R7, R11.
- KTD6. **The wake-up token never expires on a timer. A change of pause state invalidates it.** Use `Member.generates_token_for :club_wake` keyed on the club's pause time and pause reason. A wake or a later pause changes those values and kills old links. A quarterly club's link still works months later. This answers the link-validity question deferred from the brainstorm. Covers R9.
- KTD7. **Wake-up is a GET confirm page plus a POST action, and needs no login.** Mail scanners prefetch GET links, so a GET that woke the club would wake clubs at random. The one click in R9 is the single button on the page the link opens. This follows the club-unsubscribe pattern (`members#unsubscribe` and `members#process_unsubscribe`). Covers R9, R10.
- KTD8. **A woken club restarts on its normal schedule.** Wake calls the existing activate path, so `Club#generate_issues` opens an issue today that delivers at the next regular slot. No special first-issue timing. This answers the second deferred question. Covers R10.
- KTD9. **All new emails go in one new mailer, `ClubActivityMailer`, with its own delivery guards.** The `IssueMailer#deliverable?` guard requires an active club, which the nap email cannot meet. Each action checks only what it needs: the member is still active in this club, and the club is in the expected state. Covers R3, R6, R8, R10, R15.
- KTD10. **An owner's schedule change resets the countdown.** A change to frequency, day, time or timezone moves queued delivery dates, so KTD3's last-call prediction can go stale. Without a reset, a daily club switched to monthly after a warning would pause on its next issue with no last call, which breaks R4. The owner who acted on R6's advice is also clearly alive. Covers R4, R6.

### High-Level Technical Design

Directional sketch of the delivery outcome. It is not implementation code.

```mermaid
flowchart TB
  D[Issue delivery time] --> S[Mark issue sent; queue next issue]
  S --> E{Any real answer? KTD1}
  E -->|yes| N[Send newsletter; reset countdown]
  E -->|no| C[n = n + 1; set t0 if n == 1]
  C --> P{n >= 3 and this delivery >= t0 + 14d?}
  P -->|yes| Z[Pause, reason inactivity; nap email to all]
  P -->|no| L{Next issue would meet the pause rule?}
  L -->|yes| LC[Last-call notice to all]
  L -->|no| F{n == 1?}
  F -->|yes| FN[First notice to all]
  F -->|no| Q[Send nothing]
```

### Assumptions

- Pipeline mode skipped the plan-time scoping confirmation. Each bet below is recorded here for the reviewer.
- The reminder-email schedule and the reminder copy stay as they are (R12).
- The new emails reuse the simple HTML layout of `reply_reminder` with a text part, not the themed newsletter template.
- Each notice and the nap email carry the club-unsubscribe link, like the newsletter.
- The wake confirm page shows the club name and one button. A signed-out member can use it.

### Sequencing

U1 first, because every later unit reads the countdown and pause state. U2 and U3 come next: U2 calls the U3 mailer actions, so write U3's actions before U2's tests run green. U4 depends on U1 and U3. U5 depends on U1 only.

---

## Implementation Units

### U1. Club countdown and pause state

- **Goal:** Clubs record the empty-issue countdown and why they are paused.
- **Requirements:** R1, R4, R5, R7, R11, R13. KTD2, KTD5, KTD10.
- **Dependencies:** None.
- **Files:** `db/migrate/<timestamp>_add_wind_down_to_clubs.rb`, `db/schema.rb`, `app/models/club.rb`, `test/models/club_test.rb`.
- **Approach:** Add the four columns from KTD2. Add model helpers: record an empty issue, reset the countdown, pause for inactivity, and a pause-reason reader that maps nil to owner. Stamp `owner` when `active` turns false with no reason set. Clear the reason, the pause time and the countdown when `active` turns true. Reset the countdown on the existing schedule-change path (KTD10). Keep `handle_active_change` behavior.
- **Test scenarios:**
  - A new club has count 0 and no reason.
  - Setting `active: false` with no reason stamps `owner` and a pause time.
  - Pause for inactivity stamps `inactivity` and keeps it.
  - Activating a paused club clears the reason, the pause time, the count and `t0`, and generates issues.
  - An inactive club with a nil reason reads as owner.
  - Changing the delivery frequency on a club with count 2 resets the count to 0 (KTD10).
- **Verification:** `bin/rails test test/models/club_test.rb`.

### U2. Empty-issue outcome at delivery

- **Goal:** An empty issue sends the right step instead of a newsletter, and the third qualifying empty issue pauses the club.
- **Requirements:** R1–R5, R8, R12. KTD1, KTD3, KTD4.
- **Dependencies:** U1, U3.
- **Files:** `app/models/issue.rb`, `app/models/club.rb`, `app/controllers/issues_controller.rb`, `app/controllers/admin/issues_controller.rb`, `test/jobs/issue_delivery_job_test.rb`, `test/models/issue_test.rb`.
- **Approach:** Add `Issue#empty?` per KTD1. In `Issue#deliver`, mark sent and queue the next issue first (KTD4). Then branch: a non-empty issue sends newsletters and resets the countdown. An empty issue records itself on the club and runs the KTD3 decision. It enqueues the matching `ClubActivityMailer` action for every active member, or pauses with reason `inactivity` and enqueues the nap email. Leave `send_reminder_emails` unchanged. `Issue#deliver` returns the outcome (newsletter, notice, silent or paused), so the manager and admin "send now" actions show a matching flash.
- **Execution note:** Write the step-decision tests first. Use `travel_to` to cover weekly, daily and monthly clubs.
- **Test scenarios:**
  - An issue with one real answer sends newsletters to all active members and resets a count of 2 to 0 (AE1).
  - An issue whose only answers are blank sends no newsletter and counts as empty.
  - Weekly club: empty #1 sends the first notice to every active member, #2 sends "last call", and #3 pauses with reason `inactivity` and sends nap emails (F1).
  - Daily club: issue 1 sends the first notice, issues 2–13 send nothing, issue 14 sends "last call", and issue 15 pauses (AE2).
  - Monthly club: the 3rd empty issue pauses (AE3).
  - Daily club whose run crosses a DST change still pauses on issue 15 (KTD3).
  - A daily club's first notice reports 14 issues left; a weekly club's reports 2.
  - After the pause, the delivered issue is still in the database and marked sent, and no unsent issues remain.
  - Pending members get nothing at any step.
  - The first empty issue after deploy, on a club with no countdown, sends the first notice (AE6).
- **Verification:** `bin/rails test test/jobs/issue_delivery_job_test.rb test/models/issue_test.rb`.

### U3. Club activity emails

- **Goal:** Members get playful, honest notices, the nap email and the "someone woke it" note.
- **Requirements:** R3, R6, R8, R10, R15. KTD9.
- **Dependencies:** U1.
- **Files:** `app/mailers/club_activity_mailer.rb`, `app/views/club_activity_mailer/` (html and text for each action), `test/mailers/club_activity_mailer_test.rb`, `test/mailers/previews/club_activity_mailer_preview.rb`.
- **Approach:** Add four actions: first notice, last call, napping and woken. The two notices name the empty count left and link to the next open issue (`club_issue_new_reply_url`). Owners and managers (`Member#can_manage?`) get the extra fixes block, which links to club settings. The nap email carries the wake-up link (U4 route). The woken note goes to owners and managers and names the member who woke the club. Every recipient email carries the unsubscribe link and calls `log_recipient`. Write the copy in the voice of the update emails: first person, emoji headings, light puns. Sample subjects: "🦗 Book Club: crickets", "📣 Book Club: last call", "😴 Book Club is taking a nap", "☀️ Book Club is awake".
- **Test scenarios:**
  - The first notice to a plain member has the reply link and the count left, and no fixes block.
  - The same notice to the owner includes the fixes block with the settings link.
  - The nap email includes a wake-up link and renders while the club is inactive.
  - The woken note names the member who woke the club.
  - No action sends to a member who left the club or is pending.
- **Verification:** `bin/rails test test/mailers/club_activity_mailer_test.rb`. Render each preview once.

### U4. One-click wake-up

- **Goal:** Any active member can wake an inactivity-paused club from the nap email.
- **Requirements:** R9, R10. KTD6, KTD7, KTD8.
- **Dependencies:** U1, U3.
- **Files:** `app/models/member.rb`, `config/routes.rb`, `app/controllers/club_wakeups_controller.rb`, `app/views/club_wakeups/show.html.erb`, `test/integration/club_wakeups_test.rb`.
- **Approach:** Add the `club_wake` token per KTD6. Route `GET wake/:token` to the confirm page and `POST wake/:token` to the action, with no authentication, like unsubscribe. The POST activates the club only when its reason is `inactivity` and the member is still active. It then enqueues the woken note to owners and managers and redirects with a notice. An invalid token, a non-inactivity pause or an already active club shows a friendly "can't wake this one" message, not an exception.
- **Test scenarios:**
  - A valid token: GET shows the confirm page and does not change the club. POST activates it, generates issues, clears the reason and enqueues woken notes to owners and managers.
  - A token from before a wake-and-repause cycle is rejected.
  - An admin-paused club: POST leaves it paused and shows the message (AE4).
  - An owner-paused club: POST leaves it paused (AE5).
  - A member who left the club cannot wake it.
  - A signed-out member can complete the flow.
- **Verification:** `bin/rails test test/integration/club_wakeups_test.rb`.

### U5. Pause reason on admin and settings surfaces

- **Goal:** Admins see why a club is paused, and admin suspensions are recorded as admin.
- **Requirements:** R7, R11, R14. KTD5.
- **Dependencies:** U1.
- **Files:** `app/controllers/admin/clubs_controller.rb`, `app/controllers/clubs_controller.rb`, `app/views/admin/clubs/index.html.erb`, `app/views/admin/clubs/edit.html.erb`, `app/views/clubs/_form.html.erb`, `test/controllers/admin/clubs_controller_test.rb`, `test/integration/clubs_test.rb`.
- **Approach:** On every admin save that leaves the club inactive, set the reason to `admin` and a new pause time (KTD5). Show "Paused (owner/admin/inactivity)" in the admin list status column. In club settings, an inactivity-paused club shows a one-line note that it went to sleep from quiet. The existing Activate button wakes it.
- **Test scenarios:**
  - An admin edit that deactivates a club records `admin`.
  - An admin save of an already inactivity-paused club records `admin`, and a POST with the old nap-email token leaves the club paused.
  - The admin list shows the reason for each paused club.
  - An owner deactivating from settings records `owner` (covered by U1's callback; assert once through the controller).
- **Verification:** `bin/rails test test/controllers/admin/clubs_controller_test.rb test/integration/clubs_test.rb`.

---

## Verification Contract

| Gate | Command | When |
|---|---|---|
| Unit tests per unit | `bin/rails test <files named in the unit>` | After each unit |
| Lint | `bin/rubocop` | Before commit |
| Security scan | `bin/brakeman --no-pager` | Before commit, because a new unauthenticated route is added |
| Full suite | `bin/rails db:test:prepare test test:system` | Once, before the PR |
| Email check | Render each `ClubActivityMailer` preview at `/rails/mailers` | Once, after U3 |

---

## Definition of Done

- Every R1–R15 is covered by a unit, and each unit's test scenarios pass.
- The weekly, daily and monthly step sequences (F1, AE2, AE3) are covered by tests that pass.
- No path destroys a sent issue or wakes an owner- or admin-paused club.
- `bin/rubocop` and `bin/brakeman` are clean, and the full suite passes.
- The migration is reversible, and `db/schema.rb` matches it.
- Code from abandoned attempts is removed from the diff.
