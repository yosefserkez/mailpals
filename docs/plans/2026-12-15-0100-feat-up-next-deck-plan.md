---
title: Up next as a deck of cards - Plan
type: feat
date: 2026-12-15
topic: up-next-deck
status: built
---

# Up next as a deck of cards - Plan

## Goal

Up next on home (`/clubs`) shows one question at a time. To see what else is waiting, a
member has to skip, and skipping reloads the card. To go back to a question they skipped,
they reload home. Up next should feel like a little deck of question cards on the desk: the
top one to answer, the next ones peeking out behind it, and a flick of the thumb to look
through them.

## The deck

```
        ┌──────────────────────────────────────────┐
       ┌┴─────────────────────────────────────────┐│
      ┌┴─────────────────────────────────────────┐││   ← the next two fan out to the right,
      │ Trail Fam <3 · Issue #29          1 of 3 │││     like a hand of cards
      │ Goes out today at 6 pm                   │││
      │                                          │││
      │ What made you laugh this week?           │┘│
      │ ┌──────────────────────────────────────┐ │─┘
      │ │                                      │ │
      │ └──────────────────────────────────────┘ │
      │ Skip for now             [Save and next] │
      │ 4 of 7 in Trail Fam have answered.       │
      └──────────────────────────────────────────┘
```

- **Every waiting question is a card**, in UpNext's order (soonest delivery first, then the
  answer form's order), with the current one on top (`UpNext#deck`). The card itself is
  today's card: the top line (club, issue, when it goes out, and the pill), the question as the
  heading, the field (`answers/_field`, drafts and photos), Skip for now, Save and next,
  and the answered count.
- **The next two fan out to the right behind it**, each a little shorter, as blank sheets. Offsets, not tilts, so the top card keeps the full
  width and the sheets step 12px into the page's side padding, on screen on any phone in the
  card's own `sheet` and `rule` tokens, so it reads the same in light and dark. The rest
  wait out of sight. Behind cards are `inert`: no taps, no tab stops, nothing read aloud.
- **It's a circle**, of everything to answer in every club, the pill's count. A swipe
  left, Skip for now, the pill's › or the right arrow key moves the top card to the back
  and shows the next. After the last card comes the first again. A swipe right, the
  pill's ‹ or the left arrow key brings back the one before. The page holds 10 cards (7
  ahead, 3 behind); past them the deck loads again around the next one. So a member can look ahead and go
  back to answer an earlier question.
- **Nothing under the deck.** The fan shows there's more. Where you are lives in one
  narrow pill in the card's top corner, "‹ 3 of 14 ›": the card's place among everything
  the member has to answer, across all their clubs (`UpNext#place_of`). Its arrows turn
  the deck back and on; they show only with JavaScript, and each reaches 44px. Picking a
  club from the pill is a possible next step, not built.
- **Save and next** saves that card through `UpNextController#create` and
  `AnswerSubmission`, as today. The deck comes back without it, and the card after it in
  the circle is on top (`UpNext.new(user, after: question)`), so the member carries on from
  where they were. A failed save keeps that card on top with its error.
- **Drafts are never lost.** A card moving to the back stays in the page with its form, just
  out of sight, so its draft autosave keeps running. Every card is its own form with its own
  draft controller, as the answer form is per issue.
- **At most 10 cards.** Each card is a whole form with photo tiles, so the deck holds the
  first 10 from the top card on (`UpNext::DECK_SIZE`). The rest come in as the member answers.
- **Deep links** (`/clubs?question=<id>`, from nudges and the clubs list) put that card on
  top, with the ones after it next.

## Gestures and buttons

Skip for now and the pill's › go on; the pill's ‹ goes back (each 44px to tap). Arrow keys
work too, unless the focus is in a field or the photo
viewer is open.

A swipe is only a clearly sideways drag (more sideways than down, past a few pixels).
Anything else is left to the browser, so the page still scrolls up and down over the card
(`touch-action: pan-y`). Drags that start in a field, a choice, the draft chip or the photo
row are never swipes: those are typing, picking, and moving photos. A swipe that starts on
a link or button doesn't also tap it. It works like a pile of photos you flick through: the card
follows the finger, tilting from its bottom edge, and the next card shows underneath. Let
go far enough (a quarter of the card, at most 90px) or flick it fast, and it keeps going
the way it was thrown, off the edge of the screen, and goes to the back. Otherwise it
springs back. `#up-next` reaches the screen's edges and clips there, so the page never
scrolls sideways. With reduced motion it just changes.

## Without JavaScript

Today's card, unchanged in behaviour: the top card is the only one that can be used, Skip
for now reloads home with `skip[]`, Save and next posts and reloads. With a single card, Skip for now does the same with JavaScript too, so the
member still reaches "That's the lot for now."

## Everywhere

Home is a web page, so the deck works the same in any browser and the installed app. Email
and nudges are unchanged: nudges still deep-link a question, which now opens on top of the
deck.

## Not doing

- Remembering the deck's position across visits. Skips stay "for this visit only".
- Showing the next question's words on the peeking cards. They're blank sheets: the top card
  is the one to read.
- A "shuffle". The order is still soonest first.

## Files

- `UpNext#deck`, `#deck_more?`, `after:`, `DECK_SIZE`, and per-card lookups for the saved
  answer and draft (one query each for the deck).
- `clubs/_up_next` (the section, the deck, the count), `clubs/_up_next_card` (one card).
- `up_next_controller.js`: the deck, swipes, keys and focus, plus today's focus and
  keyboard-scroll behaviour.
- `.up-next-deck`, `.deck-card` in `application.tailwind.css`.
