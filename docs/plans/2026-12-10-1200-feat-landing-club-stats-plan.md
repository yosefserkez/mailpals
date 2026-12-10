# Landing page: live club stats

## Problem

The landing page gives no sign that real people use MailPals. A visitor can't tell if clubs are alive.

## Plan

- Show up to three counts below the hero: active clubs, newsletters sent and answers written.
- An active club is not paused, has at least two active members, and sent a newsletter with a real answer in the last 90 days. Test clubs, solo clubs and abandoned clubs don't count.
- A newsletter is a sent issue with at least one real answer. Empty issues don't count.
- Answers count only if they have words or a photo (`Answer.answered`).
- Each count has a floor (10 clubs, 25 newsletters, 100 answers). Below it, the count is hidden. If all are hidden, the block is empty.
- `LandingStats.current` caches the counts for 5 minutes, so the public page can't load the database.
- The block is a turbo-frame. A small Stimulus controller reloads it from `/landing_stats` every 60 seconds and pauses while the tab is hidden.

Only aggregate counts. No club names, member names or emails.

## Out of scope

Websockets, charts and per-club stats.
