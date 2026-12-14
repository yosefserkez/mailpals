# Growth loop: the newsletter invites, links preview, verifying keeps your place

What's left of #122 ("position for friends and family") after the front-page redesign
(#151) replaced its landing copy.

## Why

Every member who reads an issue has just seen MailPals work. They each have other groups.
The newsletter never told them they could start their own. A shared invite link showed a
bare "MailPals" with no description. And the email verify link always went to the front
page, so someone who signed up to join or start a club lost their place.

## What

1. **The newsletter's last line** before the footer: "Got another group you'd love to hear
   from? Start your own club. It's free and takes two minutes." It links to `/clubs/new`, in
   both parts. Small and muted: the newsletter is about the club, not us.
2. **A default description and link preview** (`shared/_meta_tags`) on every page that
   doesn't bring its own. The front page keeps its own in `content_for :head`.
3. **Verifying keeps your place.** `require_verified_email` remembers the page (GET only)
   and the verify link goes back there; with nothing remembered, home for members and
   "Start a club" for someone with no club yet.

## Later

One-click invite acceptance, signing up from an invite link, a shorter sign-up form, and
counting clubs whose owner first came in as an invited member (the loop's own measure).
