---
title: Home Screen and "Up Next" Answering - Plan
type: feat
date: 2026-12-13
topic: home-up-next
status: draft, for discussion
---

# Home Screen and "Up Next" Answering - Plan

## Goal

Opening MailPals should answer one question: *what do I do now?* Today the home screen (`/clubs`) says the same thing twice (a "Waiting for your answer" list and the club cards both show the next issue), puts a sort menu up front, and makes members open each club to answer. This plan makes home a calm "up next" screen where a member can answer everything waiting, one question at a time, and answer the shared sections once for all their clubs.

It stays a newsletter: no feed, no scores, no streaks. Email still works end to end, and every change works in the browser and the installed app.

## What's on the home screen today

1. "📲 On your phone" (new in #130, at the end of the page)
2. "✏️ Waiting for your answer": one row per open issue, with "Answer now"
3. "Create a club" and a "Sort by" menu
4. Club cards: Active or Paused, title, "Next issue: <date>", "N members • Issue #N", "Open club"
5. Paused clubs (collapsed)
6. Footer: logo, "Signed in as <email>", a red "Sign out" button

## Proposal

### 1. Up next, answering from home

The top of home is one card: the next question waiting for the member.

```
┌──────────────────────────────────────────┐
│ Book Club · Issue #12 · goes out Sun      │
│ 🌟 One Good Thing                         │
│ Share something positive that happened.   │
│ ┌──────────────────────────────────────┐ │
│ │                                      │ │
│ └──────────────────────────────────────┘ │
│ Goes to: [✓ Book Club] [✓ Family]        │  ← only for shared sections (part 2)
│                                           │
│ [Save and next]        Skip for now       │
└──────────────────────────────────────────┘
  3 more to answer, across 2 clubs
```

- **Order:** soonest delivery first, then each issue's own question order.
- **Save and next** saves that one answer (through `AnswerSubmission`, so photos, drafts and checks all work the same) and swaps in the next card with Turbo. No page load, and focus moves to the new field.
- **Skip for now** moves the card to the end for this visit. It doesn't count as an answer.
- **Drafts carry over:** a card opens on its draft, with the same "📝 Draft" chip as the answer form.
- **Photo questions** use the same tiles as the answer form.
- **Done:** "You're all caught up. ✨" and the date of the next issue.
- **A full view is still one tap away:** "See the whole issue" opens today's answer form for that issue.
- **Links in:** reminder emails and nudges can link here (`/up-next`) instead of each issue form, and the badge count already matches.

A question qualifies when the member has no real answer (`Answer#unanswered?`) in an open issue of an active club. Admin-only sections (Announcements) show only for admins.

### 2. Answer once, send to several clubs

A shared section that's open in several clubs is **one** card, with a "Goes to" row of club chips. Club-specific questions stay one card per club.

- **Save** writes a copy of the answer into each chosen club's issue. They're separate answers after that, so a member can still change one club's answer on that issue's form.
- **Defaults:** every chip on, except Shout-outs, which name people, so they default to the first club only. (Open question below.)
- **Privacy:** the chips are always visible before saving, so nothing goes to a club without the member seeing it. Hidden members (`HiddenMember`) still apply per club.
- **Photos:** the same photo file attaches to several answers. Removing a photo from one club must not delete the file another club still uses: purge a file only when no other answer holds it. This needs a test before shipping.
- **Timing:** only issues open now. A club whose next issue opens tomorrow isn't offered. ("Also use this for my next issue there" can come later.)

### 3. Clubs list without the repetition

Below Up next, "Your clubs" is a plain list with one line of status per club, and nothing about what to answer, because Up next covers that:

```
Book Club        Issue #12 · Sun Dec 27 · ✓ answered
Family           Issue #4 · Tue Dec 29 · 2 to answer
Work Friends     Paused
```

- Tapping a row opens the club. "…" stays for owners and admins.
- **No sort menu.** Fixed order: clubs with an open issue, soonest first, then the rest, with paused clubs collapsed at the end. If people miss sorting, a small "Sort" link can come back at the bottom of the list later.
- "Create a club" becomes a small link under the list, not a big card at the top.

### 4. Tips: shown first, then kept in one place

Some cards matter once: put MailPals on your home screen, turn on nudges, and later others (reply from email, invite friends).

- **First time:** one tip card at the top of home, under Up next, never stacked, with "Got it". The newest relevant tip shows; the others wait.
- **After "Got it":** the tip lives in a "Helpful bits" section at the end of home, which is today's "📲 On your phone" grown to hold every tip. It's always in the same place, one short line each, and only for tips that still apply (no install tip inside the app).
- **Dismissals are stored on the user** (a small JSON column), so they follow the member across devices.

### 5. Account, out of the footer

Replace "Signed in as … / Sign out" with a small round initial in the top corner of every page (the header already holds the logo). Tapping it opens a short menu:

```
pat@example.com
Account settings
Sign out
```

Sign out keeps its confirm and loses the red danger style. The footer becomes just the logo. This works the same in the browser and the installed app, which has no browser chrome.

## Order of work

1. **Home tidy-up** (small): the clubs list with no repetition, no sort menu, the account menu, tips with "Got it" and "Helpful bits". One PR.
2. **Up next** (medium): the queue, one-card answering, Skip, the done state, and email and nudge links to `/up-next`. One PR.
3. **Answer once for several clubs** (medium): grouped shared sections, chips, copies on save, shared photo files. One PR, after 2.

Each needs a check in the browser on a phone, in the installed app, and from an email link.

## Open questions

1. **Shared answers by default:** should a shared answer go to every club by default (fast) or to one club until the member adds more (careful)? This plan picks "all on, except Shout-outs".
2. **Where home lives:** keep `/clubs` as home with Up next on top (this plan), or a separate `/up-next` screen that the app opens on? Keeping one home is simpler; a separate screen can be focus mode later.
3. **"Responses":** should Up next also bring comments on your answers to reply to? It fits "work through what's waiting", but it's a different kind of item. This plan leaves it for later.
4. **Skip:** for this visit only (this plan) or until the next issue?
