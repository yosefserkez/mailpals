# Unified icons around the logo

## Why

The logo (red gridded globe, speckled ink ring, green wordmark) is bold and easy to spot,
but the rest of our pictures spoke in other hands: a flat white planet on the favicon and
badge, the full logo shrunk to an unreadable home screen icon, and doodles with a pale
pink patch. Yosef wants one family, kept in the logo's red and green.

## What changes

- **App icon, favicon, maskable icon:** the logo's planet without the wordmark, on paper,
  with the logo's two sparkles. Drawn in code (`script/app_icons.js`) so every size is
  sharp and comes from one source.
- **Notification badge:** the same planet's shape, white on clear, with the grid cut out.
- **Doodles:** the same drawings with a heavier pen (2.2 to 2.7) and a bolder patch (the
  accent at 55% instead of 20%), like the logo's print. Email and push copies remade with
  `script/doodle_pngs.js`.
- **The logo itself** stays as it is.

## Not in this change

- Button and token colours: the palette work owns them. Direction agreed with Yosef: one
  main colour for buttons and links, green only where it means "done" or "saved".
- A vector redraw of the logo (needs a licensed match for the wordmark face).
