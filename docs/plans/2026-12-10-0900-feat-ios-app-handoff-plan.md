# feat: hand off from Safari to the installed app on iOS

## Problem

On iOS a tapped email link always opens in Safari. A web page can't open a home screen app: there is no URL scheme and no universal link for web apps. Safari and the app also keep separate cookies, so Safari can't tell the app is installed.

## What ships

1. The installed app reports in when it opens (`users.app_last_opened_at`, `User#uses_app?`).
2. For those members, every email link carries a handoff token (`?h=`). It is a `generates_token_for :app_handoff` token, valid 30 days. It signs nobody in.
3. In Safari, the first request moves the token into the session cookie and strips it from the URL. Nothing is stored on the server on GET, because mail scanners open links.
4. On iOS Safari, the page POSTs the token and path to `/app_handoff`. The server keeps the path for 15 minutes. The page shows: "📲 You have the MailPals app. Open it from your home screen and you'll land right here."
5. When the app opens or comes back to the front, it POSTs `/app_handoff/claim` and goes to that page.
6. Members who use the app no longer see the install banner.

## Safety

- The token can only set where the member's own app opens next, and only to a path on this site (`AppHandoff.internal_path?`).
- `/app_handoff` is throttled per IP. The claim needs a signed-in session.

## Limits

- It still takes one tap on the home screen icon. Only a native shell with universal links opens the app directly.
- Image URLs in emails also carry the token. It does nothing there.
