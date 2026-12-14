# Front page: signs of life

From #121, fitted to the redesigned front page (#151).

## Why

The front page gives no sign that real people use MailPals.

## What

- Up to three counts under the hero's button: clubs going right now, newsletters sent,
  answers written (`LandingStats`, `pages/_landing_stats`).
- A club counts as going when it isn't paused, has at least two active members and sent a
  newsletter with a real answer in the last 90 days. A newsletter is a sent issue with a
  real answer; an answer counts only with words or a photo (`Answer.answered`).
- Each count has a floor (10 clubs, 25 newsletters, 100 answers). Below it, it's hidden, and
  with all three hidden the line is gone.
- Cached for 5 minutes, so the public page never loads the database.
- Counts only: no club names, member names or emails.

## Not doing

#121 reloaded the counts every minute while the tab was open. Polling a public page for
numbers that move slowly isn't worth a route and a controller: they refresh on each visit.
