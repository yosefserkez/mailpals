---
title: Just out as a shelf of covers - Plan
type: feat
date: 2026-12-14
topic: just-out-shelf
status: built
---

# Just out as a shelf of covers - Plan

## Goal

"Just out" (home and the club page) shows one newsletter as a card and the rest as plain
lines. It should feel more like a magazine rack: each issue a cover, dated like a magazine,
with a fresh handful of its photos, and more than one on show.

## Covers

```
JUST OUT
┌───────────────────────────────┐┌────────
│ Trail Fam <3                  ││ The Ki
│ Issue #29                     ││ Issue #
│ December 7, 2026              ││ Decemb
│ [photo] [photo]               ││ [photo
│ [photo] [photo]               ││ [photo
│ 5 answers from Ann and Ben.   ││ 3 answe
│                   [ Read it ] ││
└───────────────────────────────┘└────────
```

- **Dateline, not "Went out".** The issue's date in the club's zone, like a magazine
  issue: "December 7, 2026" (`ClubsHelper#issue_date`, from `deliver_at`, the same date the
  past issue list shows).
- **A random handful of photos.** Up to 4 photos picked at random from the whole issue on
  each visit (`JustOut#summary`, `ORDER BY RANDOM()`), not always the first four. A 2×2 grid,
  so each cover reads as a collage.

## More than one: the shelf

- Covers sit side by side in a row that scrolls sideways with snap (CSS only, no
  JavaScript). On a phone each cover is a bit narrower than the screen, so the next one
  peeks in and says "there's more". One cover alone takes the full width.
- **Home:** the newest newsletter across the member's clubs, however old, then each other
  club's latest from the last week. One cover per club, newest first, at most 4.
- **Club page:** that club's latest 3 newsletters, newest first, without the club's name.
  The full archive stays in Past issues below.
- Each cover is its own photo gallery (`data-photo-gallery`), so the viewer swipes through
  that issue's photos only.
- Still read through `Scrapbook`: only sent issues with real answers, and only members and
  answers the viewer may see.

## Past issues: a wall of covers

```
📖 Past issues                Oldest first
2026
┌──────────────┐ ┌──────────────┐
│ [ph]  [ph]   │ │ [  photo  ]  │   ← up to 4 random photos, a collage
│ [ph]  [ph]   │ │ [         ]  │
│ Issue #29    │ │ Issue #28    │
│ December 7   │ │ November 30  │
│ 5 answers ·  │ │ 2 answers    │
│ 6 photos     │ │              │
└──────────────┘ └──────────────┘
```

- The list of rows becomes a grid of small covers, two across, still grouped by year
  (so the date drops the year) and still in the chosen order.
- Each cover's collage is up to 4 of its photos, picked at random on each visit
  (`Scrapbook#cover_collages`, one query for the whole club). One photo fills the square,
  two sit side by side, three put the first one tall. An issue without photos shows ✉️, or
  🦗 when nobody wrote in it.
- The whole cover is one link to the issue. The collage is decoration (`alt=""`), so a tap
  opens the issue, not the photo viewer, as the old row's thumbnail did.

## Not doing

- No carousel arrows, dots or autoplay. A sideways row is enough, and works the same in a
  browser and the installed app.
- Email is unchanged: the newsletter is the email.
