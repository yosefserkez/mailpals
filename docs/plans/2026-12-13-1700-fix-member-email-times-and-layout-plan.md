# fix: member email times, buttons and layout

## Problems

1. Reminders said "Answer by ... UTC". Most users never pick a time zone: invited and
   Google sign-ups get the server default, UTC, and there is no setting to change it.
2. "Leave this club" looked as loud as the main link. The main link was plain
   underlined text.
3. In Gmail on Android, the content and the small print sat in two columns. The mail
   layout's `<body>` used Tailwind's `flex flex-col`. Gmail keeps `display: flex` but
   drops `flex-direction`, so the body's children lined up in a row.

## Changes

- **Time zones.** `User#timezone_known?` treats UTC as "not known yet".
  `Member#time_zone` gives the member's own zone, else the club's. Every member email
  formats dates and times with it (`MailerHelper#email_date`, `#email_time`).
- **Learn the zone without a setting.** While a signed-in user's zone is unknown, each
  page carries `time_zone_controller.js`. It sends the browser's IANA zone to
  `PATCH /time_zone`, which saves the matching Rails zone once and never overrides a
  known one. Same code on the web and in the installed app. Members who only use email
  get the club's zone, which is the right guess for most clubs.
- **Buttons.** `mailer/_button`: a bulletproof table button in MailPals green, for the
  one thing to do in each email.
- **Footer.** `mailer/_footer`: a light divider, the logo, then the way out in small
  grey text, like an unsubscribe line. Every member email uses it. The "awake" email
  had no leave link and now has one.
- **Layout.** The mail layout is a plain centered table with no flexbox.

## Not doing

- No time zone setting for members. The browser and club defaults cover it.
