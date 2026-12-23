# AGENTS.md

MailPals sends private group newsletters. A club picks questions, members answer, and everyone gets one email with all the answers. Live at [mailpals.net](https://mailpals.net).

## Product rules

- Keep it simple, low tech and nostalgic. Email is the product. Do not add a feed or a dashboard for members.
- MailPals is also an installable app (a PWA, see "The app" below). Every member feature must work in all three places: email, the website in any browser, and the installed app on iOS and Android. Do not ship a feature that works in only one of them.
- The app adds convenience (nudges, the badge, drafts, sharing). It never gates anything. A member who never installs it misses nothing.
- Say no to feature sprawl. Before you add a setting, ask if a good default removes the need.
- All copy that users see follows [COPY.md](COPY.md).
- Everything users see follows [DESIGN.md](DESIGN.md): colour tokens, the two typefaces, the shared partials and the email rules. Read it before you build or restyle a page or an email.

## Stack

Rails 8.1, Ruby 4.0.10 (`.ruby-version`), SQLite, Solid Queue, Hotwire (Turbo, Stimulus, importmap), Tailwind v3, Resend for mail with Mailjet and Brevo as fallbacks (`MailProviders`), Kamal 2 on one Hetzner server.

Stay on Tailwind v3. v4 output breaks the premailer email inlining.

There are two Tailwind builds: the site (`config/tailwind.config.js` → `app/assets/builds/tailwind.css`) and email (`config/tailwind.mailer.config.js` → `lib/assets/builds/mailer.css`, `lib/tasks/mailer_css.rake`). `bin/rails tailwindcss:build` makes both; `bin/dev` watches both.

## Commands

| Task | Command |
|------|---------|
| Set up | `bin/setup` |
| Dev server | `bin/dev` |
| Unit and integration tests | `bin/rails test` |
| Everything CI runs | `bin/rails db:test:prepare test test:system` |
| Lint | `bin/rubocop` (rubocop-rails-omakase) |
| Security | `bin/brakeman --no-pager`, `bin/bundler-audit`, `bin/importmap audit` |
| Local CI | `bin/ci` |

If your shell's Ruby is not 4.0.10, Bundler fails with `GemNotFound`. Prefix commands with `mise exec ruby@4.0.10 --`.

## Deploy

A push to `main` deploys to production (`.github/workflows/deploy.yml`). The container runs `bin/rails db:prepare` on boot, so migrations run on deploy. Merge only what is ready to ship.

## Domain

- `Club` has members, issues and a schedule (`delivery_frequency`, `delivery_day`, `delivery_time`, `timezone`).
- `Member` joins a user to a club. Roles: `member`, `admin`, `owner`. `can_manage?` is true for admin and owner.
- `Issue` is one newsletter. It has `deliver_at` and, once delivered, `sent_at`. `IssueQuestion` links its questions, and `Answer` holds each member's reply.
- `IssueDeliveryJob` calls `Issue#deliver` at `deliver_at`. `IssueReminderJob` sends a reminder email to members with no real answer. It skips members who answered or sat out, and the mailer checks again as it sends. It sends no nudge. When several of a member's issues remind within 3 hours, `ReminderStagger` spaces their emails 3 hours apart, in `deliver_at` order.
- **The Sunday note** (`WeeklyNote`, `WeeklyNoteMailer`, `WeeklyNoteJob` hourly) is one email a week across all of a member's clubs: going out this week, still open, out last week. It goes out Sunday at 18:00 in the member's zone, at most once in 6 days, and only when an open issue waits for a real answer. It replaces the earlier reminders: members who get it get only the last-day reminder, and not that one if the note went out in the 12 hours before. Members turn it off from its footer (`/unsubscribe/weekly/:token`, also one-click `List-Unsubscribe`), and they then get the old reminders. The plan is in `docs/plans/2026-12-13-2100-feat-sunday-note-plan.md`.
- **Sitting one out** (`IssueSkip`, one row per member and issue): "not this time" to one issue. No reminders, nudges, Sunday-note lines, Up next cards or badge count for it, and the newsletter still comes. The way in is the reminder, the Sunday note and the answer form (`IssueSkipsController`, `/skip/:token` with the `AnswerLink` token, or signed in under the issue; GET only asks, POST saves, DELETE undoes). A real answer always wins: saving one removes the skip (`Answer`). Nobody else may see who sat out, owners and admins included, so never list it or log an analytics event for it. Read it with `Issue#sat_out_by?` and `Issue#waiting_for_reply?`. The plan is in `docs/plans/2026-12-23-1000-feat-less-pressure-plan.md`.
- **One question is enough:** the answer form shows the first question; the rest fold under "More, if you're in the mood" (`answers/_form`), open when something inside has an answer, a draft or an error. The reminder email asks only the first question.
- A real answer has words or a photo (`Answer.answered`, `Answer#unanswered?`). The form saves a row for every question, so a row alone is not an answer. Use `Issue#answered_by?` and `User#issues_awaiting_answer`.
- Pausing a club (`active: false`) deletes its unsent issues. Activating it generates new ones.

### Joining

An invite link (`/join/:code`) shows the club to anyone who has it. Signed out, it asks for a name and an email address (`JoinRequest`), makes a pending member and sends one email. That link sets a password, signs them in and joins the clubs they asked for (`User#accept_join_requests!`: pending, with no inviter). An emailed invitation signs them in too, but still waits for a yes. The page says the same for every address, so it can't be used to look people up.

### The scrapbook

A club's sent issues are its scrapbook. The plan is in `docs/plans/2026-12-13-1900-feat-club-scrapbook-plan.md`.

- Answers to a sent issue are final. `Answer` refuses new and changed rows, and the answer pages send members back to the issue. In tests, `create_answer` writes history for a sent issue as if it came in before the send.
- A sent issue's page turns to the older and newer one by title (`Issue#older_issue`, `#newer_issue`, `page_flip_controller.js`). No page count: the issue number says where you are.
- "Made by" lists every active member; those who wrote in the issue come first, in bold (`IssuesHelper#made_by`, only members the viewer can see).
- Replies (comments) are folded under each answer ("2 replies") and show who and what, never when. They open when a link points into them or after posting one.
- `Scrapbook` is the one place for "what can this member see of the club's past": sent issues, the sections each had on, members they can see, real answers. Just out, the club page, Photos (`Clubs::PhotosController`), Answers (`Clubs::AnswersController`) and club records read from it.
- Club records show on the club page and in the newsletter unless an owner or admin turns off `show_stats`.

### Inactive club wind-down

An issue with no real answers does not go out as a newsletter. The club counts empty issues in a row (`empty_issue_count`, `first_empty_issue_at`). Members get a "crickets" email on the first one and a "last call" email before the pause. After 3 empty issues and at least 14 days (club-local dates), the club pauses and members get a "taking a nap" email. Any active member can wake the club from that email (`/wake/:token`). The plan is in `docs/plans/2026-12-09-1307-feat-inactive-club-wind-down-plan.md`.

Every pause records `paused_reason`: `owner`, `admin` or `inactivity`. Read it through `Club#pause_reason`, which treats a legacy nil as `owner`.

- Only an admin can lift an admin suspension. Owners can't from settings, and members can't from a wake link.
- Any admin save that leaves a club inactive is an admin suspension (`Club#suspend_by_admin`). It voids old wake links.
- A newsletter goes out before its issue is marked sent, so a failed job can run again. An empty issue is marked sent first, because the pause deletes unsent issues and the notice links to the next one.

A club of one (`Club#alone?`) stays quiet: no reminders, Sunday-note lines, nudges or crickets until a second person joins. Its owner can still answer, and it still naps after 3 empty issues.

### Group letters

The plan is in `docs/plans/2026-12-23-1200-feat-group-letters-plan.md`. A group letter is a club that runs once, for one person (`clubs.one_off`, `honoree_name`, `honoree_email`). `GroupLetter` is the form (`/letters/new`), and `/group-letter` is the public page.

- It has one issue, ever, and no schedule: `generate_issues` and `recalculate_issue_dates` skip it. It gets no crickets, last call or nap. A pause holds it back and keeps the answers. Activated after its day, it goes out the next morning.
- On the day members get the newsletter, and `LetterJob` runs `HonoreeLetter`, the only place that decides whether we mail the honoree. That's a stranger's address someone typed: at least 2 active members wrote, the owner's email is verified, the honoree isn't in the club, and the address hasn't reported a letter or had 3 in 30 days. The letter goes once, ever (`honoree_sent_at`, claimed right before the send). When it can't go, the owner gets a copy to forward.
- `LetterMailer#letter` and `#to_pass_on` carry no club links and no tokens. The copy has no leave link on purpose: it's made to be forwarded.
- The honoree reads everyone who wrote, hidden members too. Say so wherever people write or join (`LettersHelper#letter_audience`).
- "Keep it going as a club" (`Club#keep_going!`, owner only) sets `one_off` to false and starts the normal schedule. Until then `LandingStats` doesn't count it as an active club.

### Spam prevention

The plan is in `docs/plans/2026-12-15-0000-feat-spam-prevention-plan.md`. Every limit is a default an admin can lift; never break an existing club to enforce one.

- A club holds 25 people, pending included (`InviteLimits::MAX_MEMBERS_PER_CLUB`, `Club#member_cap`, admin override `clubs.member_limit`). Clubs already past it keep everyone.
- A person can own 3 clubs, 10 once one of theirs is proven (`ClubLimits`, `Club#proven?`: 2 people joined, an issue out with answers from 2). Paused clubs count. Admin override `users.club_limit`.
- Until then, 25 open invitations across all their clubs. Invitations mostly ignored for a week are held, not sent (`InviteLimits.hold?`, `members.invitation_held_at`), until an admin releases them from the user's admin page.
- Sign-up, new club and invite forms carry `form_guard_fields` and their actions `guard_form` (`FormGuard`: a honeypot and a 2-second clock). Integration tests get a valid timestamp from `FormGuardTestHelper`. Sign-up turns away throwaway inboxes (`DisposableEmail`).
- There's no JSON API. Don't add `format.json` or jbuilder views except for the app's own JavaScript.

## Home (`/clubs`)

The plan is in `docs/plans/2026-12-13-1500-feat-home-up-next-plan.md`. Home answers "what do I do now?" and "what just landed?", top to bottom: pending invites, Up next, Just out, one tip, the clubs list.

- **Up next:** a deck of cards, one for each question the member hasn't really answered (`Answer.answered`) across their open issues, soonest `deliver_at` first, then the answer form's order (`UpNext`). Announcements only for club admins. The current card is on top and the next two fan out to the right behind it, with no arrows or counts under the deck (`UpNext#deck`, `clubs/_up_next`, `clubs/_up_next_card`, `.deck-card`). The deck is a circle of everything the member has to answer, in every club, and turns both ways (`up_next_controller.js`): a swipe left throws the top card off the screen (it tilts as it follows the finger, the next card shows under it) and goes on to the next, as do Skip for now, the pill's › and the right arrow key; a swipe right, the pill's ‹ and the left arrow key go back to the one before. Only clearly sideways drags are swipes, never ones that start in a field or the photo row. "2 of 5 to answer" sits under it. It holds at most `UpNext::DECK_SIZE` (10) cards: the ones after the top card and the last `DECK_BEHIND` (3) before it. Each card knows its neighbours in the whole circle (`UpNext#neighbours`); past the cards in the page, the deck loads again around the next one (`/clubs?question=…&turn=1`, which doesn't open the keyboard). Every card is its own form and stays in the page while it waits, so drafts keep saving. The field is `answers/_field`, shared with the answer form, with the same drafts and photo uploads, so a draft started in either shows in the other. Save and next (`UpNextController#create`, `IssueQuestionPolicy#answer?`) saves that one answer through `AnswerSubmission` and brings the deck back without it, the card after it on top (`UpNext.new(user, after:)`, Turbo Frame `up_next`, Turbo Stream on save). Without JavaScript only the top card is used: Skip for now reloads home with `skip[]` (for that visit only) and Save and next reloads `/clubs`. The plan is in `docs/plans/2026-12-15-0100-feat-up-next-deck-plan.md`. It covers questions only, not replies to comments. Answering once for several clubs is deferred. The card's top line links the club and the issue, says when it goes out (`ClubsHelper#going_out`: "today at 6 pm", "Friday") and carries a narrow pill, "‹ 3 of 14 ›": its place among everything to answer across all clubs (`UpNext#place_of`), with arrows that turn the deck. The question is the heading. Save and next sits bottom right, by the thumb. Under it, a count of who in the club has answered, never names (`UpNext#answered_count`). The polish plan is in `docs/plans/2026-12-14-0400-feat-home-polish-plan.md`.
- **Start your own:** a member who has written in 3 issues and runs no club gets one tip, "Got another group?" (`User#ready_to_start_a_club?`, tip `start_club`). It opens the new club form with their club's schedule (`?like=`).
- **Clubs list:** one line per club (`ClubsList`, `club_line_status`): clubs with an open issue first, soonest first, then the rest, then paused clubs folded away. Clubs going out today get their own heading. No sort menu. The count to answer links into Up next at that club's first question (`/clubs?question=`). There is no "⋯" menu: tapping a club opens it, with its tabs; admins find Admin tools at the bottom. "Create a club" is a button under the list and in the corner menu.
- **Just out:** a sideways shelf of newsletter covers (`JustOut#covers`, `clubs/_just_out`): the newest across the member's clubs, however old, then other clubs' latest from the last week, one per club, at most 4. Each cover has the issue's dateline like a magazine ("December 7, 2026", `ClubsHelper#issue_date`), a glimpse (one written answer quoted, picked at random, `Scrapbook#glimpses`, `issues/_glimpse`), a small row of up to 4 photos (the last one a little scattered pile with "+N" when there are more, `issues/_photo_stack`, `Scrapbook#cover_stacks`), and the answer count with "Read it" pinned to the bottom. Words come first: MailPals isn't about the photos. Photos are picked so everyone shows up: each person's first photo, people in a random order, then each one's second (`Scrapbook#cover_collages`). The next cover peeks in; CSS only. The club page shows that club's latest 3 (`JustOut.new(user, club:)`). Past issues on the club page are a wall of small covers, two across, each a collage of up to 4 photos picked the same way, or the glimpse when the issue has no photos (`issues/_past_issue`). It reads through `Scrapbook`, so only sent issues with real answers count. The plans are in `docs/plans/2026-12-14-1500-feat-just-out-shelf-plan.md` and `docs/plans/2026-12-14-2000-feat-cover-glimpse-plan.md`.
- **Menu and the way home:** no breadcrumb. Every signed-in page has the logo (it links to `/clubs`, home, never the front page) and the menu in the top corner (`shared/_account_menu`, a `<details>` closed by `menu_controller.js`): Home, each of the member's clubs, "Create a club", then the email, "Add to home screen" (until the member has opened the installed app), "Account settings" (`/account`) and Sign out. On an issue, the club's name in the masthead (and the answer form's kicker) is the way up to the club. On a club's own pages its tabs stick to the top as you scroll, with a small copy of the name flipping in above them (`.club-bar`, `sticky_controller.js`). The footer is the logo and the contact email (hi@mailpals.net). Pages that hide the footer (`hide_footer`) keep just the email.

## The app (PWA)

The plan is in `docs/plans/2026-12-09-2100-feat-pwa-push-plan.md`.

- **Files:** `app/views/pwa/manifest.json.erb`, `app/views/pwa/service-worker.js`, `public/icons/`, `public/offline.html`. The app opens on `/clubs`.
- **The app in the menu and Account settings:** until a member has opened the installed app (`User#uses_app?`, from `app_last_opened_at`), the corner menu offers "Add to home screen", linking to `/account#app`. Account settings holds the app section (`accounts/_app`): the install offer (`install_banner_controller.js`, phone browsers only, never in the installed app), the steps for iPhone and Android, and the nudge toggle. Nothing about the app sits on home (apart from the one tip), the answer form or the issue page.
- **Tips:** a new member gets one tip card at the top of home (`clubs/_tip`): "Add MailPals to your home screen" in a phone browser, "Turn on nudges" in the installed app. Only the browser knows which applies, so the server renders the card hidden and `install_banner_controller.js` or `push_controller.js` (with `tip`) shows it. Never more than one. "Got it" is a POST (`TipDismissalsController`, `UserPolicy#dismiss_tip?`) that adds the tip to `users.dismissed_tips` (`User::TIPS`), so it's gone on every device; Account settings keeps it.
- **Nudges (Web Push):** `PushSubscription` (one row per device), `PushNotification` (builds the payload; `deliver_now` sends and returns how many devices took it), `PushDeliveryJob` (sends later). `PushNotification.deliver_payload` sends to each device, drops dead ones and sets the badge. The toggle is in `accounts/_app`, run by `push_controller.js`.
  - Payloads are Declarative Web Push (`web_push: 8030`) with absolute `https` URLs. Safari 18.4+ shows them without the service worker. Keep that format.
  - VAPID keys come from `VAPID_PUBLIC_KEY` and `VAPID_PRIVATE_KEY` (GitHub secrets). Without them, push is off and the toggle is hidden. Never rotate the keys: that voids every subscription.
  - Push endpoints are allowlisted to the big push services. The server POSTs to them, so an open URL is an SSRF hole.
  - iOS allows push only in the installed app.
  - **Answer nudges are planned, not scheduled.** The plan is in `docs/plans/2026-12-13-1900-feat-paced-nudges-plan.md`. `NudgePlannerJob` runs hourly and asks `NudgePlanner` for at most one nudge per member: one question from Up next, deep-linked to `/clubs?question=` so that card opens focused. One answer is enough: an issue the member has written in gets no more nudges. It skips members who are busy (an answer saved in the last 2 hours) or outside their good hours (learned from when they answer, else 9, 12 and 19, always 8 to 21). It also waits out a gap that widens when nudges go ignored. The last day before an issue goes out tightens all of this. Each nudge is a `Nudge` row (sent, opened, declined), which is the planner's memory.
  - "Not this one" on a nudge POSTs `/nudges/:token/decline` from the service worker, without a session. That question isn't nudged again. Tag `answer-nudge`, so a new nudge replaces the old one. Typing an answer in the notification isn't possible on the web yet.
- **Badge:** the home screen icon shows `User#issues_awaiting_answer.count`. Pushes carry it, and every page load corrects it (`app_badge_controller.js`).
- **Drafts:** one `AnswerDraft` per member and question, on the server, so a draft follows the member to any device and works from the email answer link. `answer_draft_controller.js` autosaves the form; each changed answer shows a "📝 Draft" chip with its saved version and Discard. Only saved answers go out. Save (`AnswerSubmission`) turns drafts into answers. Drafts for sent issues are cleared daily.
- **Photos:** a picked photo is shrunk in the browser and stored on the draft at once (`AnswerPhotosController`, `photo_upload_controller.js`), so Save never waits on uploads. Up to `Answer::MAX_IMAGES` (5) per issue. The form shows resized copies (`:thumb`), the issue page and email `:display`. Without JavaScript, the picker is a plain file field. Upload files before a transaction, never after: Active Storage uploads after commit, and a failed upload then leaves a photo with no file (`bin/rails photos:missing` finds them).
- **Links in answers:** MailPals isn't a media player. A link alone on its line becomes something small: Spotify's one-line player or an Apple song or episode player in place (`LinkEmbed#player?`), a video (YouTube, Vimeo) as a card that loads its player only when tapped (`link_card_controller.js`), or a preview card (`LinkPreview`, fetched in the background by `LinkPreviewJob`: oEmbed first, then Open Graph, through `ssrf_filter`). Anything bigger, such as an Apple album or a TikTok, links out. Other links show a label read from the URL (`LinkLabel`). Email shows cards only. Sites we never fetch are in `LinkPreview::SKIP_HOSTS`. The plan is in `docs/plans/2026-12-14-1800-feat-rich-links-plan.md`.
- **Photo viewer:** every photo on the web is a button (`PhotosHelper#photo_button`) that opens the viewer (`shared/_photo_viewer`, a `<dialog>` in the layout, `photo_viewer_controller.js`): swipe or tap the edges to go through the photos around it (the closest `[data-photo-gallery]`), pinch or double-tap to zoom, swipe down to close. A tap on a photo never navigates; pages away from the issue put "See it in Issue #N" in the viewer instead. On the issue page several photos sit in a sideways row (`[data-photo-strip]`, which page flip ignores), sized before they load from the blob's metadata (`photo_size`). The row has one fixed height; each photo is as wide as its shape needs, up to a cap, and a wider one shows whole inside its box (`object-contain`), never cropped. Emails stack photos and have nothing to tap. The plan is in `docs/plans/2026-12-14-1200-feat-photo-viewer-plan.md`.
- **Photo captions:** each photo can have a caption, typed in a box under it in the answer form's sideways row (`:preview` copies, whole) and autosaved with the draft. They live in `answers.photo_captions`, keyed by blob id so a caption follows its photo from the draft (`answer_drafts.photo_captions`, only changes) to the answer (`AnswerSubmission`). A new photo's box opens once it's stored. `Answer#caption_for` reads one. The caption shows under its photo on the issue page and in the email, and with the name in the viewer. The sender's name shows once above their photos (`[data-photo-sender]`), in Row, Stack and the email, not under each photo; a photo answer has no words of its own and no name bar (old words moved to the first caption).
- **Photo order:** a long press on a photo in the answer form picks it up and a drag moves it (`photo_sort_controller.js`; Alt + arrow keys too). Each photo sends its blob id in `answers[id][order][]`, so the order autosaves with the draft (`answer_drafts.photo_order`, only a changed order) and Save keeps it on the answer (`answers.photo_order`). Read photos with `Answer#ordered_images` on the issue page, in the email and in the archive; photos left out go last, oldest first. Add photo sits outside the row so it never scrolls away.
- **Photo layout (Row or Stack):** a small toggle by the first section with a row of photos on an issue page. Stack shows the row as a column like the email, by CSS on `[data-photo-layout="stacked"]`, so the switch needs no reload. The choice is the member's (`User#photo_layout`, in `users.preferences`, JSON for small choices like this) and is cached on the device (`localStorage`, `photo_layout_controller.js`); whichever was set last wins, so an offline choice syncs on the next page. Each change counts in `photo_layout_switches`; `bin/rails preferences:report` says which layout members prefer.
- **Share target:** Android and desktop Chrome can share photos or text into an answer (`SharesController`). Staged files wait in the cache for a day. A daily job purges unattached blobs.
- **Links:** email links must be absolute `https://mailpals.net` URLs. Android then opens them in the installed app. iOS always opens links in the browser, so every page must work there too.
- **iOS handoff (`AppHandoff`):** for members who use the app (`User#uses_app?`), every email link carries `?h=<token>` (`ApplicationMailer#url_options`). In Safari, `capture_app_handoff` moves the token to the session and strips it from the URL, without server writes. The page then POSTs `/app_handoff` and shows "Open it from your home screen and you'll land right here". When the app opens or comes back, it POSTs `/app_handoff/claim` and goes to that page. The token signs nobody in.
- **Service worker:** it caches only the offline page. Bump `CACHE` when you change that page. Do not cache Turbo pages: they and their CSRF tokens go stale.

### Checklist for every member feature

1. It works in email, in a browser and in the installed app.
2. Each page has its own way back. The installed app has no browser back button on iOS.
3. Internal links never use `target="_blank"`: that leaves the app.
4. Every member event goes out through `Notifier` (`app/notifications`): a `Notification` subclass gives the user, `deliverable?`, the `email` and the `push`, and its `policy` picks the channel. `:push_or_email` (the default): members we reach by push (`User#reachable_by_push?`: push on, a device, the app opened in the last 30 days) get the push and no email, and the email goes if no device takes it. A notification with no push (reminders, the Sunday note) sends nothing to them: NudgePlanner's nudges cover it. `:both`: the newsletter, email always plus a push. Account mail (`UserMailer`, invitations) and broadcasts stay plain mailers. Never call a member mailer or `PushNotification` from a call site: use `Notifier.deliver_later(SomeNotification, *args)`, which decides when the job runs. Tests run `NotificationJob` inline (`notify_inline` in `test_helper.rb`).
5. Copy for nudges follows COPY.md: the club name, then a short line. No emoji anywhere: the picture is a doodle (`PushNotification` sends its tile as `icon`).
6. It follows the DESIGN.md checklist: tokens only, light and dark, shared partials, visible links, admin actions folded at the end, 44px targets.

## Growth

`Admin::Growth` (top of `/admin`) counts what matters: active clubs (2 or more people wrote in an issue in the last 60 days) and new clubs once a second person joins, by where the owner came from. `SignupSource` keeps that from a visitor's first page: another site's host, `utm_source` or `ref`, and our page with no codes or tokens. Put `?ref=name` on links we post. First-party only, never a full referrer.

## Search and AI assistants

The plan is in `docs/plans/2026-12-16-1500-feat-search-and-ai-discovery-plan.md`.

- Every response carries `X-Robots-Tag: noindex` (`config/application.rb`), photos and engines included. Only a controller that includes `SearchIndexable` can be indexed: the front page, the guides and the question pages. Never include it on a page with anything from a club, or on a token or invite link.
- Don't `Disallow` private pages in `robots.txt`. A crawler that can't open a page never sees its noindex.
- `Guide` lists the public guides. The sitemap, `/guides` and the front page read it. Add a new one to `public/llms.txt` too.
- `QuestionPack` lists the question packs (`db/question_packs.yml`): the pages at `/questions`, and the family guide, which is the `family` pack. Every prompt is also in `db/questions.yml`, word for word, and packs hardly repeat each other (`question_pack_test.rb`). Add a new pack to `public/llms.txt` too.
- "Start a club with these" carries `?questions=slug` through sign-up and the verify link to the new club form. Read it only through `QuestionPack[slug]`, the allowlist. The club's first two issues draw from the pack itself, not the questions table (`Club#question_pack`, not saved). The plan is in `docs/plans/2026-12-23-1100-feat-question-library-plan.md`.
- Titles and descriptions are `content_for :title` and `:description`; `shared/_meta_tags` makes the rest. Structured data (`SeoHelper`) says only what the page shows.
- Facts about other products on `/guides/letterloop-alternatives` come from their own pages, linked there. When you change one, check the source again and move the date. When you change a MailPals limit or price, check the guides, the front page and `llms.txt`.

## Code conventions

- Authorization uses `action_policy` (`app/policies`). Check every new controller action against a policy.
- Mailers have HTML views. Premailer inlines the CSS and builds the text part. Every email to a member carries an unsubscribe link.
- Put mail previews in `test/mailers/previews`.
- Mail goes out through `MailProviders::FailoverDelivery` (`:failover` in production): Resend, then Mailjet (click tracking off for each message), then Brevo (`MAIL_PROVIDERS`). A provider raises `MailProviders::Refused` only when it sent nothing (4xx, limits, no connection), and the next one tries. A 5xx or a read timeout is raised as is: the mail may have gone out, so no second provider sends it. Jobs that send mail include `MailLimitRetry`, which waits when every provider refused. Brevo goes last: its free plan rewrites every link through its tracker (Android then opens links in the browser), so it never takes `UserMailer` mail (`BrevoProvider#accepts?`). Mailjet and Brevo events come in at `/webhooks/<provider>/:token` (`MailWebhook`, `MAIL_WEBHOOK_TOKEN`) and land on `sent_emails` by `provider` and `message_id`. `bin/rails mail:webhooks` registers both. `MailProviders::Monitor` counts refusals per provider per day (`/admin/system`), reports the unexpected ones to `Rails.error`, and alerts admins through `AdminAlert` (email and push, throttled per key) when a quota is spent, a provider fails, or no provider will send. The plan is in `docs/plans/2026-12-15-0400-feat-notifier-and-mail-failover-plan.md`.
- Views use the design tokens (`text-ink`, `bg-sheet`, `border-rule`, `text-muted`…) and component classes (`.button`, `.card`, `.kicker`…) from DESIGN.md, never raw greys, hex or `var(--…)` classes. Repeated page parts are partials in `app/views/shared/components/`, rendered with `component "name", …`.
- Admin-only actions go in Admin tools (`component "admin_tools"`, a folded line at the bottom of a club or issue page) with room at its top for a page's own admin section (`content_for :club_admin_section`, inviting on Members), one box per page, never by a title or in the reading. Admins mostly read. Settings is in Admin tools, not a tab.
- Every link must look like a link without hover (`.link`, `.go`, `.go-row`, a button). See DESIGN.md, "Links".
- No emoji, in views, emails, subject lines or pushes. Our pictures are hand-drawn doodles: `doodle "name"` on the web, `email_doodle` in mail, a push `icon` (DESIGN.md, "Doodles").
- There are no club themes. Light and dark follow the device (`prefers-color-scheme`).
- Member emails start with `mailer/_masthead`, end with `mailer/_footer` (the leave link, small and grey) and use `mailer/_button` for the one main action. Colours and fonts come from `MailerHelper::COLORS`, `SERIF` and `SANS` as inline styles. No flexbox or grid in mail: Gmail drops `flex-direction`.
- The newsletter keeps every answer, but "Read it on MailPals" comes before the first answer, above Gmail's 102 KB clip. Keep it under that size (DESIGN.md, "Email").
- Times in member emails use `Member#time_zone` (the user's zone, else the club's) through `email_date` and `email_time`. A user's UTC means "not known yet".
- Use `generates_token_for` for links that act without login. Bind the token to the state it acts on, so a state change voids it.
- A GET request never changes state. Mail scanners open links.

## Errors

- Solid Errors (`solid_errors` gem, tables in the primary database) records everything Rails reports: unhandled request and job errors, and `Rails.error.report`. Admins see them at `/admin/errors` (behind `AdminController`) and get an email when an error is new or back after being resolved. Params and job arguments are never stored. Report handled problems with `Rails.error.report(error, handled: true, severity: :warning, context: { ... })`, never member content in the context.
- Alert admins about something that needs a look now with `AdminAlert.notify(key, subject:, body:)`. It emails and pushes, once per key per window.

## Tests

- Minitest, run in parallel. Fixtures load for every test.
- Build records with `test/support/factory_helpers.rb`: `create_club`, `add_member`, `current_issue_for`, `create_answer`, `question_for`.
- Minitest 6 has no `minitest/mock`. Use `stub_method` from `test/support/stub_helpers.rb`.
- The test DB loads the Solid Queue tables (`SolidQueueSchema.load!`), because issue callbacks query `SolidQueue::Job`.
- Write the failing test first for behavior changes.

## Gotchas

- Never link the site's stylesheet in mail. Premailer copies Tailwind's preflight `--tw-*` variables onto every element, and a newsletter grows past Gmail's clip.
- `outline` is a Tailwind utility. Don't name a CSS variant after a utility.

- `bin/rails db:migrate` also rewrites `db/cable_schema.rb`, `db/cache_schema.rb` and `db/queue_schema.rb`. Restore them with `git checkout` unless you changed those databases.
- Stage files by name. Never use `git add -A`.
- Product changes start with a plan in `docs/plans/`.
