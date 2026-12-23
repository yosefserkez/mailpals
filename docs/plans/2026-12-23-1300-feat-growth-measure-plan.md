# Know what grows MailPals, and stop mailing clubs of one

## Why

We don't know how anyone finds MailPals, so we can't tell which page or post works. Sign-ups are
a poor measure: a club of one is often a test or spam. Those clubs also fill the issue counts and
use mail quota.

## What

1. **Where people came from.** The first page a signed-out visitor opens is kept in their session:
   the outside site's host, `utm_source` or `ref`, and the page's path without tokens or codes.
   It's saved on the user at sign-up (`users.signup_source`, `users.signup_page`). People invited
   by email are "invitation"; an invite link is "invite link". First-party only: no cookie beyond
   the session, no full referrer URL, no third party.
2. **The numbers that matter,** on the admin overview: active clubs (an issue with real answers
   from 2 or more people in the last 60 days), real new clubs (2 or more people joined), and real
   new clubs by the owner's source.
3. **A club of one stays quiet.** Until a second person joins, no reminders, Sunday-note lines,
   nudges or crickets notes. Answers still work, and an issue with a real answer still goes out.
   The usual pause after three empty issues still happens, with its one email.
