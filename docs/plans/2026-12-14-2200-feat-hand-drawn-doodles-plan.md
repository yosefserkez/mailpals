# Hand-drawn doodles in place of emoji

## Why

Emoji look different on every phone and in every mail client, and they're someone
else's drawings. MailPals is nostalgic and personal: its pictures should be its own,
drawn by one hand, in the paper-and-ink look of the design system (DESIGN.md).

## What

- One set of 26 doodles, SVG, in `app/assets/doodles`: ink lines in the text colour over
  a soft accent patch, printed a little off, like a risograph. A slight wobble is baked
  into the lines.
- **Web:** `DoodlesHelper#doodle` inlines them, following light and dark.
  `section_heading` gives each club section its picture (questions, photo wall, one good
  thing, shout-outs, phone a friend, check it out, announcements).
- **Email:** PNG copies (`MailerHelper#email_doodle`), light only like the rest of mail.
- **Push:** a 192px tile per doodle in `public/icons/doodles`, sent as the push's `icon`.
  Android and desktop show it. iOS shows the app icon; it can't show a picture per push.
- **Subject lines and push titles** drop their emoji: they're plain text, so no picture
  can go there. The club name leads. COPY.md changes to match.
- Club records carry a doodle name instead of an emoji (`Scrapbook::RECORDS`).
- `script/doodle_pngs.js` remakes the PNGs from the SVGs. A test fails when a doodle has
  no copies, or a section or record has no doodle.

## Kept

`✓`, `✕`, `←`, `›` and `▾` are typographic symbols, not emoji.

## Not changed

Admin pages, and update emails written by admins (their text is theirs).
