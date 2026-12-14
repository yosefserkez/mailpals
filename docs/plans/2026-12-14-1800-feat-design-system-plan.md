---
title: One design system, light and dark - Plan
type: feat
date: 2026-12-14
topic: design-system
status: built
---

# One design system, light and dark - Plan

## Goal

MailPals publishes group newsletters. Every screen should read like a well-made small
magazine: calm, easy to read, a little nostalgic, never fancy. Today the pages were built
one feature at a time and it shows. This plan sets one design system (`DESIGN.md`), moves
every member page and the newsletter email onto it, and drops club themes for light and
dark mode that follow the device.

## Audit: what we found

A walk through every member page, partial, layout and email.

### Colour and contrast

- **Five themes, one of them half-built.** `base`, `cute`, `retro`, `dark` and `blocky`
  (not in `Club::THEMES` but still shipped). A club's owner picks one for everybody. Only
  `dark.css` overrides the hard-coded Tailwind greys, by hand, class by class.
- **Hard-coded colours everywhere.** 57 member views use raw Tailwind colours:
  `text-gray-500` (105 times), `border-gray-200` (61), `bg-gray-100` (38), plus
  `bg-amber-50`, `bg-green-50`, `ring-indigo-600`, `text-blue-600` and more. None of them
  follow a theme, so every theme other than `base` has light boxes on dark pages and grey
  on grey.
- **Failing contrast.** The comment links are `text-gray-300` on white, about 1.5:1. The
  photo layout toggle is `text-gray-500` on `bg-amber-50`-ish surfaces. The email footer is
  `#9ca3af` on white, 2.5:1. The dark theme is pure `#fff` on `#121212`, which glares.
- **The address bar is always white.** `theme-color` is `#ffffff` in the layout and the
  manifest, so the installed app shows a white bar over any dark page.

### Type

- **One face for everything.** Inter for the newsletter and for the buttons alike, so
  nothing reads like a publication.
- **The content is the smallest text on the page.** Answers are `text-sm` inside a box;
  questions are `text-lg font-semibold`; the dateline is as big as the questions.
- **Headings are picked for looks, not structure.** The issue dateline opens an `<h3>` and
  closes an `</h4>`. Club pages put the page title in an `<h3>`. Some pages have no `<h1>`.
- **Inputs under 16px** on sign in, sign up and reset (`sm:text-sm`), so iOS zooms in on
  focus.

### Layout and rhythm

- **The issue page says its name four times.** Breadcrumb, page title, card heading and
  dateline all say the club and "Issue #32", then the page turner says "Issue #31 / #33"
  and "Page 32 of 58".
- **No vertical rhythm.** Questions in one section have no space between them, so "Comments
  (1)" sits closer to the next question than to its own answer. Spacing is `mt-10`,
  `mt-6`, `mt-5`, `my-12` and `space-y-4` with no scale behind it.
- **Boxes in boxes on phones.** The body pads 16px, the issue sheet pads 16px more, and the
  answers sit in tinted boxes inside that, so the text column loses about 15% of a phone's
  width.
- **Three page headers.** The club layout, the issue layout and the account page each draw
  their own logo, breadcrumb and menu. Photos and Answers use `h2` with an emoji, Members
  uses `h3`, Account uses `h1`.

### Components

- **Buttons mean different things in different places.** `.button` is black, `success`
  only changes the hover, `secondary` and `lame` are undefined or near-duplicates,
  `warning` is orange in one modal and the same as `secondary` in the next. Auth pages
  style their own inputs with Tailwind UI classes (`ring-indigo-600`).
- **Comments shout.** Every answer shows "Comments (0)" and "Add Comment", two full-width
  links, 12 of them on an ordinary issue. They're louder than the bylines.
- **Notices in four styles.** Toasts, `bg-green-50` notices on old scaffold pages,
  `style="color: red"` alerts on the account pages, and `bg-red-50` boxes on unsubscribe.
- **Scaffold leftovers.** `clubs/show`, `members/show`, `answers/index` and `answers/show`
  are Rails scaffold views with `rounded-lg bg-gray-100` buttons; `issue_questions/index`
  has a red "+ Add Question" button. The account email and password pages are unstyled.
- **Dropdown menus** (`…` on issue cards and members) are `bg-white` with `text-gray-700`,
  so they break in dark mode.

### Email

- **The newsletter doesn't look like the page.** Arial, `|` in the dateline, `#333` text,
  a different grey for every rule, and a green button nothing else on the page matches.
- **Theme class with no theme.** The newsletter wraps itself in `theme--<theme>`, which
  only means anything for `base`.
- **Newsletters get clipped.** Gmail cuts a message past 102 KB and hides the rest behind
  "View entire message". Premailer inlined the site's whole Tailwind build, and Tailwind's
  `*` rule carries about 40 `--tw-*` variables, so premailer put them on every element. A
  newsletter with 4 questions and 24 short answers went from 12 KB to 136 KB.
- **Nothing points to the page.** The only links to the issue are small "Add Comment"
  links. A member whose newsletter is clipped never sees the photos in full, the viewer or
  the replies.
- **Each email builds its own frame.** The newsletter is a whole HTML document inside the
  mailer layout; the others wrap themselves in `md:` classes that mail clients ignore.

## Decisions

1. **No more themes. Light and dark follow the device** (`prefers-color-scheme`). No
   setting: a good default removes the need (AGENTS.md, "Say no to feature sprawl"). The
   `clubs.theme` column goes.
2. **Two faces.** Source Serif 4 (self-hosted, latin, 51 KB a style) for what people read:
   mastheads, questions, answers, comments, page titles. Inter, already self-hosted, for
   what people tap: buttons, labels, tabs, meta lines. Email uses Georgia, the closest
   face every mail client has.
3. **Colour tokens, not colours.** Every member page uses a small set of named colours
   (`paper`, `sheet`, `ink`, `muted`, `rule`, `accent`, `action`, `danger`, `highlight`)
   that change in dark mode. Raw Tailwind greys and hex values stay out of member views.
   Email can't read CSS variables, so it uses the light values as hex, from one helper.
4. **The content is the biggest thing on the page.** Answers are 18px serif body text, no
   box. Questions are serif headings. Names are small bold bylines. Chrome is small sans.
5. **Replies are quiet.** One line under an answer: "Reply", and "· 2 replies" folded,
   only when there are some. Open, they show who and what, never when.
6. **One masthead.** The issue page states the club and issue once, magazine style: club
   name, then "Issue #32 · December 1, 2026", then "Made by …" with the people who wrote in bold.
   No breadcrumb: the logo goes home, the menu lists Home and every club, and the club's
   name in the masthead leads up to the club.
7. **Shared partials for repeated parts**, in `app/views/shared/components/` through the
   `component` helper: page header, section label, empty state, notice, auth frame. Each
   partial documents its locals.
8. **DESIGN.md is the source of truth.** AGENTS.md points to it and gets a design
   checklist, the same way COPY.md governs words.

9. **Email gets its own small stylesheet** (`config/tailwind.mailer.config.js`, built to
   `lib/assets/builds/mailer.css`): no preflight, no opacity variables, the tokens as hex.
   The same newsletter is now 22 KB after inlining.
10. **The newsletter stays whole, and points to the page first.** Email is the product
    (AGENTS.md), so every answer still goes out. Its first screen is the masthead, one line
    on who's in it ("Answers from Ana, Bob and Cy, and 4 photos.", also the inbox preview)
    and a full-width "Read it on MailPals" button, above any clip point. The button comes
    again after the last answer.
11. **One mail frame.** `layouts/mailer` draws the paper and the sheet; every email starts
    with `mailer/_masthead`, has at most one `mailer/_button` for its main action (the
    newsletter's repeated "Read it" is the one exception) and ends with `mailer/_footer`.

A preview-only newsletter (a teaser that sends everyone to the page) was considered and
left out for now: a member who never opens the site would miss the issue, which the
product rules don't allow. With the size fixed and the button on top, the page is one tap
away for everyone who wants it.

"Made by" still lists every active member: the club makes the issue together, and that
rule is tested (`issue_mailer_test.rb`). Only its look changes.

## The issue page, after

```
MailPals                                    (≡ Y)

← Issue #31                            Issue #33 →

┌───────────────────────────────────────────────┐
│ Book Club                            (serif)  │
│ ISSUE #32 · DECEMBER 1, 2026         (kicker) │
│ ─────────────────────────────────────────────  │
│ Made by Yosef, Oren, ari and Ephraim          │
│                                               │
│ If your life was a genre of music,            │
│ what would it be?                (serif, 22)  │
│                                               │
│ OREN                         (byline, sans)   │
│ Punk rock. Wanna be cool but more             │
│ punk than rock.                  (serif, 18)  │
│ Reply                         (small, muted)  │
│                                               │
│ YOSEF SERKEZ                                  │
│ Folk                                          │
│ Reply · 1 comment                             │
│                                               │
│               ───                             │
│ What is the smallest thing for which you      │
│ are grateful?                                 │
│ …                                             │
└───────────────────────────────────────────────┘
```

On a phone the sheet runs edge to edge; on a wider screen it sits on the desk as a sheet
of paper with the small paper stack behind it.

## Build order

1. Tokens, fonts, base styles and component classes (`application.tailwind.css`,
   `tailwind.config.js`). Remove the theme stylesheets.
2. Remove themes: model, settings, admin, controller params, Stimulus controller,
   migration, tests.
3. Shared partials.
4. Issue page, answers and comments.
5. Layouts: page header, footer, toasts, modal, account menu, menus.
6. Home, club page, Photos, Answers, Members, settings.
7. Answer form and Up next.
8. Auth, account, unsubscribe, share and updates pages. Delete the dead scaffold views.
9. The newsletter email and the mail partials.
10. DESIGN.md, AGENTS.md.

The admin area keeps its own plain, light look (COPY.md lets it be technical).

## Checks

- Contrast: every text token pair at 4.5:1 or better in both modes; `faint` is for
  decoration only (checked by the numbers in DESIGN.md).
- Tests: update the theme tests away, keep every selector other tests use (`.button`,
  `#up-next`, `data-*` hooks), and add tests for the masthead, the quiet comments and the
  dark `theme-color`.
- Email: `lib/assets/builds/mailer.css` has no `--tw-` text and stays under 10 KB
  (`tailwind_build_test.rb`); the newsletter has "Read it on MailPals" before the first
  answer (`issue_mailer_test.rb`).
- Look at the issue page, home, the answer form, sign in and the newsletter in light and
  dark, on a phone and a laptop width.
