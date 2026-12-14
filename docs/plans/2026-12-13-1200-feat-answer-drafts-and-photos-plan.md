---
title: Answer Drafts and Photo Uploads - Plan
type: feat
date: 2026-12-13
topic: answer-drafts-and-photos
---

# Answer Drafts and Photo Uploads - Plan

## Why

Members got a 500 when they saved answers with photos. Two bugs combined:

1. The Rails 8.1 upgrade moved `aws-sdk-s3` from 1.170 to 1.247. Since 1.178 the SDK adds a CRC32 checksum to every upload, and Active Storage also sends `Content-MD5`. Cloudflare R2 rejects a request that carries both.
2. Active Storage uploads a file after the database commit. When the upload failed, the photo rows were already saved with no file behind them. Those answers count as answered and would go out as broken images.

The photo form also had smaller problems. Every photo question shared one `id`, so a second picker opened the first. Remove showed only on hover, so phones couldn't remove a photo. Removing a photo deleted the file during the request. Photos were shrunk to quality 0.2 with no size limit. A failed shrink dropped the photo without a word. A failed save lost the member's typing. A photo caption printed raw HTML tags.

## What members get

- **Photos upload as soon as they're picked.** Each is shrunk in the browser (long edge 2048 px, JPEG 0.82) and stored on the member's draft. Save doesn't wait on uploads, and it waits on its own for any still running.
- **One draft per answer, kept on the server.** Typing, picked photos and saved photos marked for removal autosave. The draft is there next time, on any device, and from the email answer link.
- **Drafts are marked.** A small "📝 Draft" mark sits on each changed answer's heading row, with "Saved version" (the words in the newsletter) and "Discard". "Discard all drafts" sits next to the save status. Draft photos carry a "Draft" tag. Only saved answers go in the newsletter.
- **Photo tiles don't move.** Every photo is a fixed square. ✕ removes it. A removed saved photo dims in place with Undo over it. Upload progress, the Draft tag and Try again sit on the image.
- **Up to 5 photos per issue** (one photo question per issue, so 5 per answer).
- **Clear errors.** Errors show next to their question. The member's typing stays. A failed upload says so and offers Try again, and Save stops until it is retried or removed.

Without JavaScript the form still works: the picker is a plain file field and Save sends the files.

## The app corner

The install banner used to sit at the top of every page on a phone browser, and the nudge toggle at the top of the clubs page. Both now live in one quiet "📲 On your phone" section at the end of the clubs page (the app's home). It's always in the same place and never covers the newsletter or the answer form. Each part shows only where it works. The section needs no dismiss, because it's out of the way.

## How it works

- `config/storage.yml`: `request_checksum_calculation` and `response_checksum_validation` set to `when_required`.
- `AnswerDraft` (new table): one row per member and question. `content` is nil when the words match the saved answer, `removed_image_ids` lists saved photos marked for removal, and draft photos attach to the draft. `AnswerDraft.record!` drops a draft that no longer changes anything.
- `AnswerDraftsController` (autosave, discard) and `AnswerPhotosController` (add, remove) answer JSON under the signed-in reply routes and under the answer-link token (`AnswerDraftAccess`). An issue that went out takes no drafts.
- `AnswerPhoto.store!` checks the claimed type and size, uploads, then checks the type read from the bytes.
- `AnswerSubmission`: plain file uploads go to storage before the transaction. Removals destroy attachments in the transaction, and the files purge after commit (`dependent: :purge_later`). Draft photos move to the answer without a re-upload, and the draft goes.
- Variants: `:thumb` (240 px square) for the form and `:display` (1600 px) for the issue page and email, both preprocessed.
- Cleanup: unsaved uploads are unattached blobs, purged daily after 2 days (existing job). Drafts for sent issues are cleared daily (`clear_stale_answer_drafts`).
- `bin/rails photos:missing` lists answer photos whose file isn't in storage. `REMOVE=1` deletes those records.

## After deploy

Run `bin/rails photos:missing` in production. If it lists photos from the outage, check them, then run it with `REMOVE=1`.

## Next: the newsletter layout (separate PR, not urgent)

The goal is a calmer newsletter, not a flashier one: cleaner, easier to scan, less to take in. Options to weigh:

- **Sideways row of photos per member.** Keeps a long photo wall short. Apple Mail and iOS Mail scroll `overflow-x: auto` well, but Gmail and Outlook support it unevenly, and Outlook on Windows ignores most CSS. A hidden overflow can also hide photos from members who don't think to swipe, and portrait and landscape photos in one row need a fixed height with cropping.
- **Grid in the email.** Square thumbnails in a table, 2 or 3 across, each linking to the full photo on the issue page. Works in every client. Crops each photo to a square.
- **Vertical in the email, better on the web.** Keep the email as it is (it now sends resized photos, and the caption shows once), and give the issue page the sideways row or a lightbox on the web and in the app.

Whatever we pick needs a look at the issue email in Gmail, Apple Mail and Outlook before it ships.
