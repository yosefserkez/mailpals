---
title: Paced, one-question nudges and staggered reminder emails - Plan
type: feat
date: 2026-12-13
topic: paced-nudges
status: built (this PR)
---

# Paced, one-question nudges and staggered reminder emails - Plan

## Goal

Nudges should feel like a friend tapping you on the shoulder with one easy question, at a moment you tend to have a minute. They shouldn't feel like a pile of homework.

Today every issue queues its own reminders when it is created: a month, a week, 3 days and 1 day before it goes out. Each one sends an email and a nudge to every member who hasn't answered. A member of three clubs on the same schedule gets three emails and three nudges at the same minute. Each nudge only says "Got a minute to answer?" and opens the whole form.

This plan treats the two channels differently:

- **Email stays scheduled.** It is the product, and nobody wants more of it. Same reminders, same count, but a member in several clubs gets them a few hours apart, not all at once.
- **Nudges become dynamic.** No nudges are queued in advance. A planner runs every hour and, for each member with nudges on, decides whether now is a good moment and which one question to ask.

## Nudges

### How it works

`NudgePlannerJob` runs every hour (Solid Queue recurring). For each user with a device that accepted nudges, `NudgePlanner` either sends one nudge or does nothing. Every nudge is logged in `nudges` (who, which question, sent, opened, declined), and the planner learns from that log.

### What a nudge asks

One question, taken from the member's Up next queue (`UpNext`), so it follows the same rules: open issues of active clubs, no real answer yet, and announcements only for club admins.

Which question, in this order:

1. **Last day first.** A question whose issue goes out within a day comes first.
2. **Fresh before repeated.** A question that has never been nudged comes before one that has. A question is nudged at most twice, and the second time only on its last day.
3. **Rotate clubs.** Prefer a different club from the last nudge, so the nudges are spread over a member's clubs.
4. Then Up next's own order: soonest delivery, then the issue's question order.

A question the member turned down ("Not this one") is never nudged again. It still waits in Up next and on the answer form.

### The words

COPY.md: an emoji, the club name, then a short line. The question itself is the line.

| Situation | Title | Body |
|-----------|-------|------|
| A question | ✏️ Book Club | What made you laugh this week? |
| A section | ✏️ Book Club | 🌟 One Good Thing: Share something positive that recently happened. |
| Last day | ⏰ Book Club | Goes out in 5 hours. What made you laugh this week? |

Each nudge has the tag `answer-nudge`, so a new one replaces an unread older one on the lock screen instead of stacking up.

### Actions

- **Tap, or "Answer":** opens home with that question as the Up next card (`/clubs?question=…`), field focused. Save and next carries on from there.
- **"Not this one"** (Android and desktop, where the service worker runs): the worker POSTs to `/nudges/:token/decline` without opening the app. The token is signed and bound to the nudge (`generates_token_for`), and is void once used. Safari shows the nudge on its own (Declarative Web Push) and has no buttons on iOS. On macOS Safari the button just opens the question, so nothing is lost.

**Typing the answer in the nudge itself** isn't possible on every platform yet. Declarative Web Push actions can only open a URL. Safari has no text field in notifications, and Chrome's text-reply action never shipped beyond an experiment. AGENTS.md says a feature must work everywhere, so a nudge opens straight onto its question instead. If Safari and Chrome ship text replies, the nudge already carries everything a reply action needs: the question and a signed token.

### When

The planner sends a nudge only when all of these hold:

- **Waking hours:** between 8:00 and 21:00 in the member's time zone (`Member#time_zone`).
- **A good hour for this member:** the hours they usually respond. It learns these from the last 60 days of saved answers and tapped nudges: the 3 busiest local hours. With fewer than 5 data points it uses 9:00, 12:00 and 19:00. On a question's last day, any waking hour will do.
- **Not busy answering:** no answer saved in the last 2 hours. They're here already.
- **Enough time since the last nudge.** The gap shrinks as the deadline nears: 24 hours with more than 3 days left, 12 hours with 1 to 3 days, 4 hours on the last day.
- **Back off when ignored:** each nudge in a row that wasn't opened and whose question still has no answer doubles the gap (up to 3 days, or 8 hours on the last day). Opening one, answering, or tapping "Not this one" resets it.
- **Not a brand-new issue:** the issue has been open at least a day, unless it's the last day. The old reminders waited a day too.

### What else changes

- `Issue#send_reminder_emails` no longer nudges. Reminder emails are unchanged apart from the stagger below.
- Nudges for "the issue is out" and "a comment on your answer" stay as they are: they are about something that just happened.
- The badge works as before.
- Analytics: `push_nudge_opened`, `push_nudge_declined`, and `push_answer_saved` when the nudged question gets saved from Up next.

## Reminder emails: the stagger

Reminders keep their schedule (`REMINDER_INTERVALS`) and their count. When a reminder fires, `ReminderStagger` checks the member's other open issues that are still waiting for them. If any of those have a reminder within 3 hours of this one, the reminders go out 3 hours apart, soonest issue first. The wait is capped at half the time left before the issue goes out. The mailer already skips a reminder whose member answered in the meantime, so a late one never nags someone who's done.

## Not in this plan

- One reminder email that covers several clubs (a digest). It means fewer emails, but it's a different email. Worth discussing.
- Pacing the "issue is out" nudges when several clubs go out at the same moment.
- Moving reminder emails onto the planner.

## Open questions

1. **Defaults:** 8:00 to 21:00 waking hours; default good hours 9:00, 12:00 and 19:00; gaps of 24, 12 and 4 hours. Are these right for MailPals members?
2. **Twice per question** at most: is a second nudge on the last day welcome, or too much?
