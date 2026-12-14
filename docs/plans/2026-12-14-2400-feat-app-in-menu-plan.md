# The app moves to the menu and Account settings

## Why

"Helpful bits" sat at the end of home: a heading and one line, often "Nudges are on for
this phone." It showed on the page members visit most, for something they set once.
Adding MailPals to the home screen should be offered until it's done, but from one
place you can always find, not on every page.

## What changes

- **Home** loses Helpful bits. The one tip for new members stays at the top (`clubs/_tip`).
- **The menu** offers "Add to home screen", with the app doodle, until the member has
  opened the installed app. We already track that: `users.app_last_opened_at`
  (`User#opened_app!`, `#uses_app?`). It links to Account settings.
- **Account settings** gets "The app" (`accounts/_app`, at `/account#app`):
  - Not installed yet: what the app adds, an "Add to home screen" button where the
    browser offers one (Android, desktop Chrome), the Share steps on iPhone, and written
    steps for iPhone and Android that always show, so a laptop can read them too.
  - Installed: "MailPals is on your home screen."
  - The nudge toggle for this phone, where push works.
- Nothing about the app is added to the answer form or the issue page.

## Not doing

- No new setting or column: opening the installed app is the signal.
- No banner across the top of every page.
