# feat: MailPals as an installable app, with phone nudges

## Goal

Members can put MailPals on their home screen, answer from there, and get a phone nudge when something needs them. Email stays the product. Every feature works in email, in a browser and in the installed app. Nothing needs the app.

## What ships

1. **Installable app (PWA).** A real manifest (name, square icons, maskable icon, shortcuts, `launch_handler`, `handle_links`), iOS meta tags, and a service worker with an offline page. The app opens on `/clubs`.
2. **Install banner.** Signed-in members on a phone browser see a small banner. Android and Chrome get an "Add to Home Screen" button (`beforeinstallprompt`). iOS gets "Tap Share, then Add to Home Screen". "Not now" hides it for 30 days. The installed app never shows it.
3. **Phone nudges (Web Push).** A member turns them on per device. Turning them off removes that device. No settings beyond that.
   - ✏️ Reminder to answer, on the same schedule as the reminder emails, only to members with no real answer.
   - 📬 The issue went out (newsletter outcome only).
   - 💬 Someone commented on your answer.
4. **Declarative Web Push.** Payloads use the `web_push: 8030` format with absolute URLs. Safari 18.4+ shows them even when the service worker does not run. Other browsers hand them to the service worker, which reads the same fields.
5. **Nudge buttons.** Each nudge has one action ("Answer now", "Read it", "Reply") on Android and desktop.
6. **App badge.** The home screen icon shows how many open issues still wait for your answer (Badging API). Pushes carry the count, and every page load corrects it.
7. **"Waiting for your answer" on the clubs page.** Open issues you have not answered sit at the top with an "Answer now" button.
8. **No reminder when you already answered.**
   - A blank saved form no longer counts as an answer (`Answer.answered` scope, same rule as `Answer#unanswered?`).
   - `IssueMailer#reply_reminder` checks again at send time, so an answer made after the job queued the email cancels it.
9. **Drafts, always.** The answer form keeps unsaved text and choices in `localStorage`, on the web and in the app. A reload or an interruption brings them back with a "Discard draft" option. A successful save clears the draft.
10. **Share target.** Android and desktop Chrome list MailPals in the share sheet. Shared photos or text wait until the member picks a question, then attach to that answer. Photos go only to photo questions.
11. **Smooth page changes.** Turbo cross-fades pages with the View Transitions API. Reduced motion turns it off.
12. **Links open in the app.** Email links are now `https://mailpals.net/...` (they were `http`). Android opens in-scope `https` links in the installed app. `handle_links: preferred` does the same on desktop Chrome.

## Design

- `PushSubscription` (user, endpoint, keys, user agent). Upsert by endpoint, so a device that changes accounts moves to the new user. Max 10 per user, oldest dropped.
- Endpoint hosts are allowlisted (FCM, Apple, Mozilla, Windows). The server POSTs to the endpoint, so an open URL would be an SSRF hole.
- `PushNotification` builds the payload. `PushDeliveryJob` sends to each device, adds the badge count, and deletes expired or invalid subscriptions. It does not retry, because a retry resends to devices that already got it.
- VAPID keys come from `VAPID_PUBLIC_KEY` and `VAPID_PRIVATE_KEY`. Without them, push is off and the UI hides the toggle.
- The service worker caches only the offline page. Turbo pages and CSRF tokens go stale in a cache.
- The share sheet posts without a CSRF token, so `POST /share` only stages files in the cache for the signed-in member. Attaching them is a second, CSRF-protected `PATCH /share`. A daily job purges unattached blobs older than 2 days.

## Limits

- iOS never opens a tapped link in a home screen app. Only native apps get universal links. On iOS, email links open in the browser, and every page works there.
- iOS has no share target for web apps, and push works only in the installed app.

## Not now

- Native app shells (Hotwire Native). Revisit if iOS reach is too low.
- Fewer reminder emails for members with nudges on. That is a product call.

## Rollout

1. Keys are generated once and stored as GitHub Actions secrets `VAPID_PUBLIC_KEY` and `VAPID_PRIVATE_KEY`. A copy sits in the local `.env`. The deploy workflow writes them to `.env`, and `.kamal/secrets` reads them from there.
2. Deploy. Never rotate the keys: rotation voids every subscription.
