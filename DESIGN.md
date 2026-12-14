# DESIGN.md

How MailPals looks, on the web, in the installed app and in email. Read it before you add a
colour, a size, a box or a new kind of page. Words follow [COPY.md](COPY.md); this file is
the same thing for looks. The reasoning is in
`docs/plans/2026-12-14-1800-feat-design-system-plan.md`.

## Principles

- **Editorial: a small, well-made publication.** Every screen should read like a good newsletter or
  magazine: plain, warm, nostalgic, never flashy. No gradients, no glass, no badges for
  their own sake.
- **The content is the biggest thing on the page.** Questions, answers and photos come
  first. Chrome (menus, buttons, counts) is small and quiet. Comments are quieter still.
- **Contrast first.** Every text colour is 4.5:1 or better on its background, in light and
  dark. Numbers below.
- **Light and dark follow the device.** No themes, no setting.
- **One way to do each thing.** Reach for a token, a component class or a shared partial
  before you write new classes. If none fits, add one here and use it everywhere.

## Colour

Colours are tokens: CSS variables holding RGB channels in
`app/assets/stylesheets/application.tailwind.css`, used through Tailwind
(`text-ink`, `bg-sheet`, `border-rule`, `bg-ink/5`). Dark values switch on
`prefers-color-scheme`. Never use raw Tailwind greys, ambers or hex values in member views.

| Token | Use | Light | Dark |
|---|---|---|---|
| `paper` | The desk behind the page | `#f6f3ec` | `#141311` |
| `sheet` | Cards, the issue sheet, menus | `#fffdf8` | `#1d1b18` |
| `ink` | Text, headings | `#1f1c18` | `#ebe6dd` |
| `muted` | Secondary text, meta lines, hints | `#6a645a` | `#a49e93` |
| `faint` | Borders and decoration; as text only for the reply line (see below) | `#8c8579` | `#77716a` |
| `rule` | Hairlines, card borders | `#e3ddd1` | `#35322d` |
| `accent` | The issue number, small editorial marks | `#b8262f` | `#f2737a` |
| `action` | The main button, links that act: the ink, like a printed letter | `#1f1c18` | `#ebe6dd` |
| `action-ink` | Text on `action` | `#fffdf8` | `#1d1b18` |
| `success` | Done and saved: "✓ Saved", "✓ Answered", an open issue. Never a button | `#1b7040` | `#7cc395` |
| `danger` | Destructive actions, errors | `#b42318` | `#f8877c` |
| `warning` | Draft and caution notes | `#925406` | `#f0b45a` |
| `highlight` | A linked comment, a draft mark | `#fbefc4` | `#3b3322` |

Contrast on `sheet` (WCAG):

| Pair | Light | Dark |
|---|---|---|
| ink | 16.7 | 13.8 |
| muted | 5.8 (5.3 on paper) | 6.5 (7.0 on paper) |
| accent | 6.2 | 6.1 |
| action | 16.7 | 13.8 |
| action-ink on action | 16.7 | 13.8 |
| success | 6.0 (5.5 on paper) | 8.3 (8.9 on paper) |
| danger | 6.5 | 7.2 |
| warning | 5.9 | 9.3 |
| ink on highlight | 14.7 | 10.0 |
| faint | 3.6 (decoration, the reply line) | 3.6 (decoration, the reply line) |

Black and red are the colours, as in the logo. Green is only a helper that says "done"; it
is never a button. The `mailpals-*` brand colours are for the logo and marketing pages only.

`theme-color` (the address bar and the installed app's status bar) is `#f6f3ec` in light
and `#141311` in dark: two `<meta name="theme-color" media=…>` tags in the layout. The
manifest carries the light one.

## Type

Two faces:

- **Source Serif 4** (`font-serif`, self-hosted in `app/assets/fonts/`, latin, roman and
  italic) for what people read: mastheads, page titles, questions, answers, captions,
  comments. `h1` and `h2` are serif by default.
- **Inter** (`font-sans`, the default) for what people tap and scan: buttons, labels, tabs,
  bylines, meta lines, counts.

Sizes (Tailwind `fontSize` in `config/tailwind.config.js`), a step under the browser's
defaults: MailPals reads like a letter, not a billboard. Email keeps its own sizes.

| Class | Size | Use |
|---|---|---|
| `text-masthead` | 32px | The issue masthead on wide screens |
| `text-title` | 24px | Page titles, the masthead on phones |
| `text-question` | 20px | A question on the issue page, the Up next card |
| `text-2xl` / `text-xl` / `text-lg` | 22 / 19 / 17px | Cover titles, card headings |
| `text-reading` | 17px / 1.65 | Answers and other reading text (`.reading`) |
| `text-base` | 15px | Interface text (the body's size) |
| form fields | 16px | Inputs, textareas, selects: under 16px iOS zooms in on tap |
| `text-sm` | 13.5px | Bylines, labels, secondary lines |
| `text-meta` | 13px | Meta lines: dates, counts, "Reply" (`.meta`) |
| `text-xs` | 12px | Kickers (`.kicker`), chips |

Reading text sits in a measure of about 65 characters (`max-w-measure`). Weights: 400 for
reading, 600 for headings and bylines, 700 only for buttons. Italic is for captions and
asides, never for emphasis in the interface.

## Getting around

There's no breadcrumb. Three things get you anywhere:

- **The logo** goes home (`/clubs`) when signed in, the front page when not.
- **The menu** in the top corner (a menu mark and your initial): Home, each of your clubs,
  "Create a club", then your account. "Create a club" is also a button under the clubs
  list on home. The installed app has no back button on iOS, so this must be enough
  on its own.
- **The club's name on the page** is the way up from an issue to its club: the masthead,
  the answer form's kicker, an answer page's kicker. Inside a club, its tabs.

On a club's own pages the tabs stick to the top as you scroll (`.club-bar`,
`sticky_controller.js`), so you always know which club you're in. The big name scrolls
away with the page; once the tabs stick, a small one-line copy flips in above them, in
one quick fade. Never animate a size while scrolling: it moves the page and it jumps.
Menus and the modal open over it.

A club's name inside a sentence is a title, so it's in italics (`<cite>`), like a
magazine's: "The next issue of *Nakamura Musings* arrives on …". It isn't a link there.

A page with its own parent outside this (an account sub-page, an issue's question editor)
gets a back link in its `page_header`.

## Links

Phones have no hover, so every link shows it's a link at rest. Colour alone, or an
underline that appears on hover, doesn't count. Pick by what the link is:

| Look | Class | For |
|---|---|---|
| Underlined text | `.link` | A link inside text or a meta line: a name in club records, "Oldest first". |
| A small icon, then the word | — | A quiet action that mustn't compete with the reading: "↩ Reply", in `text-faint`, no underline. |
| Words, then a small `›` | `.go` | A name or title that leads somewhere: a club's name, an issue's title. The masthead adds `.title-link`. |
| A row that ends in `›` | `.go-row` | A whole row or card that opens something: a club on home, account settings, updates. |
| A button | `.button` | An action. |
| An arrow | `←` / `→` in the text | Turning pages and going back ("← Members"). |

Menu items live inside a menu, so they need no mark. Photos open the viewer and say so
with a zoom cursor; they never navigate.

## Admin tools

Club admins (owners and admins) read the newsletter like everyone else and rarely need to
do anything, so their tools stay out of the way: folded, at the end of the page, never by
a title or between answers. Admin things are dashed (`border-dashed border-faint`), carry
a small shield and say "For club admins" when open, so it's clear the rest of the club
doesn't see them.

- **Admin tools** (`component "admin_tools"`, its block is the `.menu-item`s): one quiet
  line, "Admin tools ›", at the very bottom of every club page and every issue. Open, it
  lists the tools in place. On a club: Club settings, Invite people, Edit the next issue's
  questions. On an issue: Edit issue, Deliver now or again, Delete issue
  (`issues/_admin_actions`).
- **One admin area per page.** Admin work that needs room goes at the top of that same
  Admin tools box, never in a second box: on a club page, `content_for
  :club_admin_section` (Members puts inviting there, and drops the "Invite people" link to
  itself). A link can open it (`?invite=1`), and it opens by itself when it's the obvious
  next step (a club with no one else in it yet).
- In a "…" menu that mixes both (an issue card), the admin items sit last, under a dashed
  rule and the same "For club admins" label.
- Per-row admin controls (a member's "…" menu on Members) stay on their row.

Every member sees the same tabs. Settings is in Admin tools, not a tab.

## Space and layout

- The page is one column, `max-w-2xl`, `px-4` on phones. Wider screens get more paper
  around the sheet, not more columns.
- Spacing steps: 4, 8, 12, 16, 24, 32, 48px (Tailwind 1, 2, 3, 4, 6, 8, 12). Within a group
  use 8–16; between sections 32–48.
- Separate with space and hairlines (`border-rule`), not boxes. A box (`.card`) means "this
  is one thing": the issue sheet, the Up next card, a settings group.
- Corners: `rounded` on photos and chips, `rounded-md` on buttons and fields, `rounded-lg`
  on cards and menus. Nothing rounder.
- Shadows: none, except menus (`shadow-lg shadow-ink/10`), the Up next card's offset
  shadow (`.deck-card`), and the issue sheet's paper stack from `sm` up (`.journal-page`).
- Touch targets are at least 44px tall (`.button` is).
- A sideways row (photos, covers) inside a grid needs `grid-cols-[minmax(0,1fr)]` on the grid
  or `min-w-0` on the item. A grid column otherwise grows to the row's full width and the
  whole page scrolls sideways on a phone.
- Every sideways row gets `.scroll-row`: no scrollbar on touch screens, a thin one with a
  mouse. The next item peeking in shows there's more.

## Doodles

**No emoji.** Our pictures are hand-drawn doodles, one set in one hand: ink lines in the
text colour over a bold red patch printed a little off, like the logo's screen print.
They're how MailPals says "crickets", "taking a nap" or "Photo Wall". Logo, app icon,
badge and doodles are one family: heavy ink, the logo's red, a little off register.

- **Files:** one SVG each in `app/assets/doodles` (48×48, round 2.7 pen, the patch is
  `.doodle-tint`). The wobble is in the lines themselves, not a filter: a filter breaks
  when its first copy sits in a hidden element.
- **Web:** `doodle "crickets"` inlines it at 1.5em, on the text's line; pass `class:
  "h-12 w-12"` to size it alone. The lines are `currentColor` and the patch is the
  accent, so it follows light and dark. Decorative by default (`aria-hidden`): the words
  next to it carry the meaning. Pass `label:` when it stands alone.
  `section_heading(section)` is a section's title with its doodle (each section has one of
  the same name).
- **Email:** `email_doodle "crickets", size: 28` is the PNG copy
  (`app/assets/images/doodles`): mail clients don't show SVG. `alt` is empty, so the
  heading reads the same with images off. `mailer/_masthead` takes `doodle:`.
- **At icon size:** the club tabs use `doodle name, class: "tab-doodle"`: heavier lines
  so it reads at 20px, and the patch only on the tab you're on. Issues is `newspaper`,
  Photos `photo_wall`, Answers `scrapbook`, Members `members`. Plain interface icons
  (menu, close, arrows, settings) stay lucide line icons; anything with a meaning a
  member would recognise is a doodle.
- **Answered:** a club's line on home shows `answered`, a prize ribbon, once every
  question is answered. It's the reward, so it sits beside the word, not in place of it.
- **Push:** the push's `icon` is the doodle on a paper tile (`public/icons/doodles`).
  Android and desktop show it; iOS shows the app icon.
- **Subject lines and push titles** are plain text: the club name, then the hook. No
  emoji there either (COPY.md).
- **A new doodle:** draw it on the same grid and pen, then `node script/doodle_pngs.js`
  to make its email and push copies. `doodles_helper_test.rb` fails without them.
- **Symbols are not emoji.** `✓`, `✕`, `←`, `›` and `▾` are type and stay.

## Icons

Every icon is the logo's planet without the wordmark: the red gridded globe and its
speckled ink ring, on paper. One shape, bold enough to spot in a notification. All of them
come from `node script/app_icons.js`; change the planet there, never by hand.

- **The browser tab** is the exception: the planet as one bold white shape (no grid, which
  is noise at 16px) with the two sparkles, on the logo's red filling the square, so it
  holds its own next to other tabs. `public/icon.svg`, `public/icon.png` (512px) and
  `public/favicon.ico` (32px).
- **The home screen:** `public/icons/icon-192.png`, `icon-512.png` and
  `apple-touch-icon.png`, square (the phone rounds them). `maskable-512.png` keeps the
  planet inside Android's safe zone.
- **The notification badge** (`public/icons/badge-planet-96.png`) is the planet's shape,
  white on clear, with the grid cut out: Android tints it and uses only the shape.

## Components

### CSS classes

| Class | What |
|---|---|
| `.button` | The main action: `action` fill, `action-ink` text, 44px tall. One per screen. |
| `.button.secondary` | Outlined. Other actions next to the main one. |
| `.button.minimal` | Text only, underlined on hover. Cancel, Skip, Back. |
| `.button.danger`, `.secondary.danger`, `.minimal.danger` | Destructive, in the same three weights. |
| `.card` | `sheet` box with a `rule` border. |
| `.kicker` | Small caps line over a title: "ISSUE #32 · DECEMBER 7, 2026". |
| `.reading` | Serif reading text. |
| `.link`, `.go`, `.go-row` | Links: see "Links". |
| `.meta` | A muted 13px line. |
| `.label`, `.hint`, `.field-error`, `.input` | Form parts. |
| `.chip` | A small rounded count or state ("Draft", "3 to answer"). |
| `.deck-pill` | The Up next card's corner pill, "‹ 3 of 14 ›": a count with an arrow each side. 28px tall to look at, 44px to tap. |
| `.menu`, `.menu-item`, `.menu-item.danger` | A pop-over menu (`<details>` + `menu_controller.js`). |
| `.rows` | A list split by hairlines: settings, members, sessions. |
| `.up-next-deck`, `.deck-card` | The Up next deck on home: the top card with the offset shadow, the next two fanned out to the right behind it as blank sheets (they step into the page's side padding), the rest out of sight (`data-deck-place`). Turned by `up_next_controller.js`. |

`outline` is a Tailwind utility; never name a variant after one.

### Shared partials

Render them with `component "name", locals` (`ApplicationHelper#component`), from
`app/views/shared/components/`. Each partial lists its locals at the top.

| Partial | Use |
|---|---|
| `page_header` | Title, optional subtitle, back link and `actions:` on the right. Every page that isn't the issue or home. |
| `section_label` | A section heading on a page ("Up next", "Past issues"). |
| `empty_state` | Nothing here yet: a line, a hint and an optional `action:`. |
| `notice` | An inline note: `tone: :info`, `:warning` or `:danger`. |
| `admin_tools` | The folded "Admin tools" line at the bottom of a club or issue page. Takes a block of `.menu-item`s. |
| `field` | A label, a field, a hint and its error, for a form builder. |
| `submit_button` | A form's Save, with an optional Cancel. |
| `auth_frame` | Sign in, sign up, password pages: a centred card. Takes a block. |
| `message_page` | A one-message page (unsubscribed, link expired). Takes a block. |
| `footer` | The site footer. |

Also shared: `shared/_site_header` (logo and menu), `shared/_modal`,
`shared/_toast`, `shared/_account_menu`, `shared/_photo_viewer`, `issues/_masthead`,
`answers/_answer`, `comments/_thread`.

Partials take explicit locals (`actions:`, `action:`); don't test `block_given?` in a
partial: Rails always passes one.

## The newsletter

The issue page and the email are one publication.

- **Masthead, once.** Club name (serif, a link up to the club), then a kicker: the issue title in `accent` and the
  date. "Made by …" under a hairline: everyone in the club, with the people who wrote in
  this issue first and in bold. The site header is just the logo and the menu.
- **Turning pages:** "← Issue #31" and "Issue #33 →", no page count.
- **Questions** are serif headings (`text-question`), with a short rule between them.
- **Answers** have no box: the name as a small sans byline, then the words as `.reading`
  text. Photos get the name once above them, then each its own caption.
- **Replies are a side conversation.** Under each answer: "↩ Reply" and, when there are
  any, "· 2 replies ›", folded, in `faint`, the quietest line on the page, with no
  underline (the arrow says it's tappable). `faint` is 3.6:1: enough for a control
  (3:1), a step under body text, on purpose. Open, each reply is the name, then the words, a size down,
  under a `rule` line, oldest first. No times, no "2 days ago": who said what is all that
  matters. They open by themselves when a link points into them or after you post one.
- On phones the sheet runs edge to edge; from `sm` up it sits on the paper with a small
  paper stack behind it.

## Email

Mail clients can't read CSS variables, `@media (prefers-color-scheme)` reliably, flexbox
or grid, so email is built differently but looks the same.

- **Frame:** `layouts/mailer` draws the paper and a 640px sheet. Every email starts with
  `mailer/_masthead` (title, optional kicker), has one `mailer/_button` for its main action
  and ends with `mailer/_footer` (logo, and the leave link for member emails). Set the
  inbox preview line with `content_for :preheader`.
- **Colours** are the light tokens as hex, from `MailerHelper::COLORS`. Fonts are
  `MailerHelper::SERIF` (Georgia, for reading text) and `MailerHelper::SANS`. Write them as
  inline styles; email is light only (`color-scheme: light`).
- **Stylesheet:** `config/tailwind.mailer.config.js` builds `lib/assets/builds/mailer.css`
  from `lib/assets/mailer/mailer.tailwind.css`, with no preflight and no opacity
  variables. Premailer copies every matching rule onto every element; the site's build put
  ~40 `--tw-*` variables on each and made newsletters 136 KB. Never link the site's CSS in
  mail. `tailwind_build_test.rb` checks the mail build stays small.
- **Size:** Gmail clips a message past 102 KB. A newsletter with 24 answers is about 22 KB.
  Keep per-answer markup short; photos are links to resized copies, not attachments.
- **Inbox line:** the sender is the club ("Book Club via MailPals"), the subject says
  which email it is, and every email sets `content_for :preheader` with something the
  subject doesn't say. The layout pads it with invisible spaces so the masthead never
  runs on into the preview. `assert_premailer_rendered` checks the preheader is there and
  doesn't repeat the subject.
- **Drive to the page.** The newsletter carries every answer, but its first screen is the
  masthead, one line on who's in it, and a full-width "Read it on MailPals" button, above
  any clip point. The button comes again after the last answer.
- No flexbox or grid; stack blocks or use tables. Dividers are 1px coloured table rows:
  premailer garbles `border-top` colours.

## Dark mode

- `darkMode: 'media'`; tokens switch in one `@media (prefers-color-scheme: dark)` block.
  Most views need no `dark:` classes at all. If you reach for `dark:`, you probably want a
  token.
- Photos keep their colours. Never invert them.
- Check every new screen in both modes.

## Checklist for a new screen or email

1. Only tokens for colour; no raw greys, hex or `var(--…)` classes in views.
2. Serif for what people read, sans for what they tap.
3. One `.button` (primary) per screen; everything else `secondary` or `minimal`.
4. Reuse a shared partial; if you copy markup twice, make a partial.
5. Every link looks like one without hover (`.link`, `.go`, `.go-row`, a button).
6. Admin-only actions go in the page's one Admin tools box, folded at the end.
7. Works at 360px wide, in light and dark, in the installed app (its own way back).
8. Text contrast 4.5:1 or better; touch targets 44px.
9. Email: masthead, one button, footer, inline styles from `MailerHelper`, no flex or
   grid, and the main link to the page on the first screen.
10. No emoji, in views, emails, subject lines or pushes. Use a doodle ("Doodles").
