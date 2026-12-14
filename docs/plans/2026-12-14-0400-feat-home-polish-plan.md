---
title: Home polish - the Up next card first, a calmer clubs list - Plan
type: feat
date: 2026-12-14
topic: home-polish
status: built
---

# Home polish - Plan

## Goal

Home (`/clubs`) already answers "what do I do now?". This plan makes that answer easier
to read on a phone, without new screens or settings. The Up next card is the primary action,
so it gets the focus. The clubs list gets easier to scan. Same look: black and white, plain
type, one card, one list.

## Up next card

```
┌──────────────────────────────────────────┐
│ Trail Fam <3 · Issue #29          ┌────┐ │   ← club links to the club, issue to the issue
│ Goes out today at 6 pm            │1/3 │ │   ← stamp: this issue's progress
│                                   └────┘ │
│ Is there any aspect of your identity     │   ← the question is the heading
│ you sometimes feel you must suppress…    │
│ ┌──────────────────────────────────────┐ │
│ │                                      │ │
│ └──────────────────────────────────────┘ │
│ Skip for now            [Save and next]  │   ← primary on the right, by the thumb
│ 4 of 7 in Trail Fam have answered.       │
└──────────────────────────────────────────┘
```

- The question is the heading. The section title ("🤔 Questions") only shows for the other
  sections (Photo Wall, Shout-outs…), where it tells the member what kind of answer fits.
- Times say when, like a friend would: "today at 6 pm", "tomorrow at 6 pm", "Friday",
  "Jan 4" (`ClubsHelper#going_out`). The member's zone is the request zone.
- "See the whole issue" leaves its own line. In the top line, the club name links to the club
  and the issue number links to the issue page.
- Progress is per issue ("1 of 3", `UpNext#position_in`), drawn as a small dashed stamp.
  The cross-club tally goes: the clubs list shows each club's count.
- One warm line under the buttons: "4 of 7 in Trail Fam have answered." or "Nobody in
  Trail Fam has answered yet. Be the first." (`UpNext#answered_count`). No names, so no
  answers are spoiled before the newsletter.
- Save and next sits bottom right, Skip for now bottom left.
- On phones, when the field takes the focus and the keyboard opens, the card scrolls so the
  buttons stay in view (`up_next_controller.js`, `visualViewport`).
- The caught-up state uses the same wording for times.

## Just out

Home answers two questions: what to do now (Up next) and what just landed. Under Up next,
"Just out" features the newest newsletter across the member's clubs (`JustOut`):

```
JUST OUT
┌──────────────────────────────────────────┐
│ Trail Fam <3 · Issue #28                 │
│ Went out yesterday                       │
│ [photo] [photo] [photo] [photo]          │
│ 14 answers from Ann, Ben and 3 others.   │
│                              [ Read it ] │
└──────────────────────────────────────────┘
The Kinder · Issue #60 · Monday       Read
```

- The newest sent issue with real answers, however old, so home always shows the last
  newsletter. Empty issues never went out as newsletters, so they don't count.
- Other clubs' latest issues from the last week follow as short lines (at most 3).
- It reads through `Scrapbook`: only members and answers the viewer may see. Names are
  fine here: the issue has gone out.
- The club page shows the same card for that club only, under the open issue
  (`JustOut.new(user, club:)`), without the club's name.
- "Read it" is an outline button, so Save and next stays the one solid button on home.

## Clubs list

```
GOING OUT TODAY
Trail Fam <3                       3 to answer
Goes out today at 6 pm · Issue #29

YOUR CLUBS
In My Life                         5 to answer
Goes out Friday · Issue #9

[ Create a club ]
```

- Two lines per club: the name, then a grey status line. No more mid-phrase wrapping.
- The count is a link: it opens that club's next question in Up next
  (`/clubs?question=<id>#up-next`, the same parameter nudges use).
- Clubs whose issue goes out today get their own small heading.
- No "⋯". It was a link to Settings that looked like it just opened the club. Tapping the
  club opens it, and its tabs (Settings for admins) are there.
- "Create a club" is a button.

## Page chrome

- Home drops the "Clubs" title (it stays for screen readers) and uses a smaller logo, so the
  card's field is above the fold on a phone.
- "Helpful bits" loses its emoji. "Turn off" for nudges is underlined, like the other links.

## Not doing

- A "Dear Trail Fam…" placeholder in the field.

## Everywhere

Home is a web page, so this works the same in a browser and in the installed app. Email is
unchanged, and it already carries the newsletter itself. Every link works without
JavaScript.
