---
title: Photos - a sideways row on the issue page, and a viewer everywhere - Plan
type: feat
date: 2026-12-14
topic: photo-viewer
status: built
---

# Photos - Plan

## Goal

Photos are the warmest part of a newsletter, and on the web they're the clumsiest. An answer
with five photos stacks them full width, so the page gets long. A tap on a photo jumps to
the issue (club photos, answers archive, Just out) or does nothing (the issue page, the
answer form). Nothing lets you look closely.

This settles the open question in `2026-12-13-1200-feat-answer-drafts-and-photos-plan.md`
("vertical in the email, better on the web"): the email stays as it is, and the web and the
app get a sideways row and a photo viewer.

## 1. A sideways row on the issue page

- An answer with two or more photos shows them in one row that scrolls sideways
  (`overflow-x: auto`, scroll snap). One photo still shows full width.
- Every photo in the row is the same height, and its width comes from its own shape, so a
  portrait and a landscape photo sit side by side uncropped.
- A photo's caption sits under it, as wide as the photo.
- Nothing moves while photos load: each `<img>` carries the photo's `width` and `height`
  (from the blob's metadata, scaled to the `:display` size), so the browser saves the space
  before the file arrives. A photo without metadata falls back to a square.
- The row is 12rem tall on phones (18rem from `sm`). That suits iPhone photos: a 4:3
  landscape is about 80% of the screen wide, a 3:4 portrait about 40%, so the next photo
  always peeks in and says "there's more".
- A photo wider than the cap (80% of the screen, less the page's padding) shows whole,
  scaled down inside its box (`object-contain`). No photo is ever cropped.
- Swiping the row scrolls the row. It doesn't turn the page (`page_flip_controller.js`
  ignores swipes that start on a row).
- The email is unchanged: photos stacked, full width, in every mail app. Sideways scrolling
  is unreliable in Gmail and Outlook.

## 2. The photo viewer

One viewer for every photo on the site (`photo_viewer_controller.js`, `shared/_photo_viewer`,
a `<dialog>` in the layout).

- **Tap a photo** to open it full screen on black. The photo opens; nothing navigates.
- **Swipe** sideways for the next and previous photo, or **tap** the left or right edge.
  Arrow keys and the ‹ › buttons do the same on a computer.
- **Pinch** to zoom (up to 4×), drag to look around, **double-tap** to zoom in or back out.
- **Swipe down**, tap ✕ or press Escape to close. Focus goes back to the photo you opened.
- A tap in the middle hides and shows the caption and buttons.
- The caption says who shared it ("Ann") and the count ("2 of 5"). On pages away from the
  issue (club photos, answers archive, Just out) it also links to the issue
  ("See it in Issue #12"), which is now the only way from a photo to its issue.
- "The photos" are the ones around it: a whole issue page, a whole club photos page, one
  answer in the archive, one Just out card, one answer form field.
- It loads the full `:display` copy of the photo it shows and its neighbours, not the
  whole gallery.
- Without JavaScript a photo is a plain image: nothing to tap, nothing breaks.

## 3. A caption on each photo

Members can add a caption to each photo they share, and it shows with their name wherever
the photo does.

- In the answer form, each photo sits on its own line with a caption box beside it
  ("Add a caption", up to 200 characters). Captions autosave with the draft like the words
  do, and Save puts them in the newsletter. A photo still uploading gets its box once it's
  stored.
- Captions live on the answer (`answers.photo_captions`), keyed by the photo's blob, so a
  caption follows its photo from the draft to the answer. Unsaved caption changes live on
  the draft (`answer_drafts.photo_captions`). Removing a photo drops its caption.
- Like the words, captions are final once the issue goes out.
- Issue page: the caption sits under its photo, the width of the photo. Email: under each
  photo, small. Viewer: the name, then the caption. Club photos: under the name.
- Without JavaScript, saved photos get caption boxes; a new photo can take a caption after
  it's saved.

## 4. Where it applies

| Page | Before | After |
|------|--------|-------|
| Issue page | Stacked full width, no tap | Sideways row; tap opens the viewer |
| Club photos | Tap opens the issue | Tap opens the viewer, with "See it in Issue #N" |
| Answers archive | Tap opens the issue | Tap opens the viewer, with the link |
| Just out (home, club page) | Tap opens the issue | Tap opens the viewer, with the link |
| Answer form and Up next | No tap | Tap a saved, draft or uploading photo to view it; ✕ still removes |
| Share target page | No tap | Tap to view |
| Past issues list | The row opens the issue | Unchanged: the thumbnail is the row's icon |
| Email | Stacked full width | Unchanged |

## Everywhere

- It works the same in a browser and in the installed app, on iOS and Android.
- The viewer is a `<dialog>`, so it has its own close and the app never leaves the page.
- `prefers-reduced-motion` turns off the slide and zoom animations.
- Page zoom stays on: the viewer handles its own pinch, so the page's viewport is unchanged.
