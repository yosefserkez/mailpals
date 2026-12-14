---
title: Covers show a glimpse of the words, not just the photos - Plan
type: feat
date: 2026-12-14
topic: cover-glimpse
status: built
---

# Covers show a glimpse - Plan

## Problem

The Just out covers (`docs/plans/2026-12-14-1500-feat-just-out-shelf-plan.md`) are built
around a 2×2 photo grid. An issue with no photos gets a short cover next to a tall one, with
"Read it" floating in the middle of empty space. And a photo grid says the issue is about
pictures, when MailPals is mostly words: people answering questions.

## Glimpse

Each cover shows a glimpse to draw the member in: one answer, quoted, picked at random on
each visit from the issue's written answers (`Scrapbook#glimpses`).

```
┌──────────────────────────────────┐
│ Trail Fam                        │
│ Issue #56                        │
│ November 2, 2026                 │
│                                  │
│ What made you laugh this week?   │   ← the question, small
│ ┃ My nephew tried to teach the   │   ← the answer, cut to a few lines
│ ┃ dog to say "mama" and the dog  │
│ ┃ just sneezed on him…           │
│ ┃ — Oren                         │
│                                  │
│ [ph] [ph] [ph] [ph]              │   ← photos, one small row, only if any
│                                  │
│ 2 answers from Oren.   [Read it] │   ← always at the bottom
└──────────────────────────────────┘
```

- Words come first; photos are a small row of up to 4 under them, as before the shelf. The
  glimpse is the story, the photos a hint.
- Only written answers to text questions are quoted (not picks from a list). The excerpt is
  cut on a word to about 180 characters and clamped to 4 lines on screen.
- It reads through `Scrapbook`: sent issues, sections the issue had on, members the viewer may
  see, real answers. Names are fine: the issue has gone out.
- The count and "Read it" share the last line, pinned to the bottom, so covers side by side
  line up and a short cover has no gap in the middle.
- An issue with photos but no words shows the photos alone; that's fine.

## Past issues

The wall of covers keeps its square. With photos, the collage; without, the square holds the
glimpse instead of ✉️ (the answer, clamped, and the name). Still one link per issue. 🦗 stays
for an issue nobody wrote in.

## Photo rows on the issue page: the name once

A row of one person's photos repeated their name under every photo. The name now sits once
above their photos (`[data-photo-sender]`), and each photo has only its caption under it. Same
in Stack and in the email. The full-screen viewer still shows name and caption together, since
there a photo is on its own.

## Not doing

- No AI summaries or "highlights". A real answer, as written, is the glimpse.
- No other email change: covers are web only.
