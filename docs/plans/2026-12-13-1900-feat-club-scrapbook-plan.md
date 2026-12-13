---
title: The Club Scrapbook - Plan
type: feat
date: 2026-12-13
topic: club-scrapbook
status: in progress
---

# The Club Scrapbook - Plan

## Goal

A club's past issues should feel like an old journal you pull off the shelf. Over time the
club becomes something worth coming back to: to flip through, to see how people's answers
changed, and to look at the photos. This plan does five things:

1. Answers to a sent issue are final.
2. An issue page turns like a page: older and newer issue, by button, arrow key or swipe.
3. The club page gets a clearer order and stops repeating the open issue under "Next up".
4. Two new ways to look back: a photo wall and an answers archive you can filter by member.
5. "Club records": a few friendly superlatives (most answers, most photos, on a roll). On by
   default; an owner or admin can turn them off.

It stays a newsletter. Nothing here is needed to take part, and email still carries
everything that matters.

## 1. Answers to a sent issue are final

Today `Answer` refuses updates after delivery, but the edit page still opens with "Changes you
make now show up only on the MailPals website", and the issue card's menu still offers "Edit
answer" on sent issues.

- `AnswersController` sends `new`, `edit`, `create` and `destroy` for a sent issue back to the
  issue page: "This issue already went out, so its answers are final."
- `Answer` refuses new rows on a sent issue too, not only updates (the guard was `on: :update`).
- The issue card hides "Edit answer" once the issue is sent.
- Drafts, photos, answer links and shares already refuse sent issues. Tests pin that.

## 2. Flip through the issues

On a sent issue's page:

```
 ← Issue #11            Page 12 of 14             Issue #13 →
 ┌─────────────────────────────────────────────────────────┐
 │  Book Club                                               │
 │  Issue #12 | December 1, 2026                            │
 │  ...answers...                                           │
 │                         — 12 —                           │
 └─────────────────────────────────────────────────────────┘
 ← Older                                           Newer →
```

- Order is by `sent_at`. Only sent issues are pages; a preview of an open issue has no flip
  bar.
- An issue nobody answered stays a page: "Nobody wrote in this one. 🦗" Skipping it would make
  page numbers jump.
- A past page leaves out sections nobody wrote in, so it isn't a list of bare headings.
- `page_flip_controller.js`: left and right arrow keys, and a horizontal swipe, follow the
  links. Plain links without JavaScript. A short page-turn fade, off under
  `prefers-reduced-motion`.
- Each page keeps the breadcrumbs (Clubs / Book Club / Issue #12), so the installed app always
  has a way back.
- Club admins find "Deliver again" and "Delete issue" at the foot of a sent issue's page, in a
  "🛠️ For club admins" block, since the past issue list no longer has a menu (part 3).

## 3. The club page

Today: open issue card, "Next up" (which repeats the open issue, because `Issue.upcoming` is
`deliver_at > now`), then past issues as big cards in two columns.

New order:

1. **Open now:** the open issue's card, unchanged. (Another change is adding an answer shortcut
   there; this plan does not touch it.)
2. **Next up:** only issues that are not open yet.
3. **🏆 Club records** (part 5), when on.
4. **📖 Past issues:** a compact list, grouped by year, newest first, with a "Oldest first"
   toggle. Each row: title, date, "5 answers · 2 photos", and a small photo from that issue if
   there is one (🦗 when nobody wrote).

The club nav gains "Photos" and "Answers" between "Issues" and "Members", and tightens on
phones so the items fit. That nav is the one way in; the pages don't repeat it as tabs.

## 4. Photos and answers

Both read from `Scrapbook` (one model), so the rules can't drift:

- only sent issues,
- only sections the issue had turned on,
- only members the viewer can see (`Member#can_see?`, the hiding feature),
- only real answers (`Answer.answered`).

**📸 Photos** (`/clubs/:id/photos`): every photo, newest issue first, grouped under the issue's
title and date. Thumbnails (`:thumb`); a tap opens the issue at that answer, where the photo is
full size. 48 per page, "Older photos" at the end.

**✍️ Answers** (`/clubs/:id/answers`): every answer, grouped by issue then question, with a row
of member chips on top ("Everyone", "Alice", "Bob"...). Picking a member shows only theirs: what
Bob said over two years, in one place. 10 issues per page.

## 5. Club records

Over the club's sent issues, current active members the viewer can see:

| Record | Rule |
|--------|------|
| ✍️ Most answers | count of real answers |
| 🗓️ Shows up most | count of issues with at least one real answer |
| 📸 Most photos | count of photos |
| 🔥 On a roll | issues answered in a row, counting back from the latest issue anyone answered |

- Ties list everyone ("Alice & Bob").
- A record whose best is 0 is left out. No records at all until a sent issue has an answer.
- Each name links to that member's answers.
- A line for the viewer: "You: 7 answers · 3 photos · 2 in a row". No ranks, no last place, no
  guilt.
- **Setting:** `clubs.show_stats`, default on. "Club records" toggle in club settings for owners
  and admins. Off hides them on the club page and in the newsletter.
- **Email:** the newsletter carries a two-line records block before "Next up", and a link
  "📖 Flip back through past issues" to the club page.

The home-screen plan said "no scores, no streaks". This is a deliberate, softer exception: the
club can switch it off, it celebrates rather than ranks, and nothing nags about it.

## Checklist

1. Email, browser, installed app: the flip bar, photos and answers are plain pages with
   absolute links from email; the newsletter carries the records and a link back.
2. Every new page has breadcrumbs back to the club.
3. No `target="_blank"` on internal links.
4. No new email events, so no new nudges.
5. Copy follows COPY.md.
