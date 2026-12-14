# Notifier and mail failover

## Why

We send through Resend's free plan: 100 emails a day, 3,000 a month. We hit the daily cap
often. `ResendLimitRetry` then holds mail until midnight UTC, so it arrives up to a day
late. Members who use the app also get most news twice, as an email and as a push.

MailPals is a free, open-source project. The goal is $0 a month.

When this plan is done:

- A member who gets pushes gets email only for the newsletter and for account mail.
- Mail that one provider refuses goes out through the second provider.
- Every member event goes through one notifier, so a new channel or provider is one
  class, not a change at every call site.

## Decisions

- **Providers: Resend free, then Mailjet free, then Brevo free.** Together that is
  about 600 sends a day (100 + 200 + 300) at $0. Cloudflare Email Service was the first
  choice, but its free plan sends only to addresses verified in our own account. Members
  need Workers Paid ($5 a month), which breaks the $0 goal. Resend Pro ($20 a month) is
  out for the same reason. The order comes from `MAIL_PROVIDERS`, so a swap is a config
  change.
- **Brevo goes last, and never takes account mail.** Brevo's free plan rewrites every
  link through its click tracker, and only Enterprise accounts can turn that off. The
  redirect still lands on `mailpals.net` with our click token, but Android then opens
  the link in the browser, not the app. `UserMailer` mail carries sign-in and join
  tokens, so it skips Brevo (`BrevoProvider#accepts?`) and waits for another provider.
- **Push replaces email for everything except the newsletter, for members we can reach
  by push.** Account mail (verification, password reset, invitations) stays email. Push
  can't reach someone who has no account yet, and these messages must arrive. Admin mail
  and broadcasts stay email.
- **"Reachable by push"** means push is on (`PushSubscription.enabled?`), the user has at
  least one subscription, and they opened the app in the last 30 days
  (`app_last_opened_at`). Web Push can't tell us whether a phone showed the push. Recent
  app use is the best proof we have that the device still gets them. Turning off nudges
  on the last device deletes the subscription, so email comes back on its own.
- **Push first, email when no device accepts.** The notifier sends the push in the job,
  not in a second job. If no subscription accepts it (all expired or invalid, or a
  network error on each), it sends the email. This gives no fallback for a push that
  the service accepted but the phone never showed. The 30-day rule limits that risk.
- **Reminders for push members are the paced nudges we already send.**
  `NudgePlanner` already nudges each open question on its own schedule, including the
  last day. For push members, `reply_reminder` emails and the Sunday note stop. We add
  no second reminder push.
- **Fail over only on errors that prove the provider sent nothing.** That covers 429
  (rate limit or quota), the documented quota and plan errors, and connection failures
  before a request is sent (refused, DNS, open timeout). A read timeout or a 5xx might
  mean the provider accepted the mail, and a second send would duplicate it. Those raise
  and don't fail over.
- **Remember a provider's quota is spent.** When a provider says its daily quota is
  spent, we mark it spent in `Rails.cache` (Solid Cache) until the next midnight UTC.
  Later sends then skip it without an API call.
- **Mail that needs one-click unsubscribe goes only through a provider that supports
  it.** The Sunday note and broadcasts set `List-Unsubscribe` and
  `List-Unsubscribe-Post`. The Brevo docs say they accept "only non-standard headers".
  Each provider declares what it supports. A message skips a provider that can't carry
  its headers, and it waits for the next one that can.
- **No notification gem.** Noticed would add tables and a framework for two channels.
  The notifier is a few plain Ruby classes, the same as `PushNotification` today.
- **No Cloudflare, so no Worker or wrangler setup.** If a provider later needs a Worker,
  it goes under `cloudflare/` with its own `wrangler.jsonc`. Nothing in this plan needs
  one.

## Step 0: verify before building

Do a real check with a Brevo free account and the `mail.mailpals.net` domain. Write down
the results here before you start step 2.

1. Volume by mailer for the last 30 days, from `/admin` (email stats by mailer). This
   gives the expected volume after the push change. If the newsletter alone is over
   about 400 on a busy day, stop and rethink the plan.
2. Brevo sends our rendered `htmlContent` and `textContent` together, with no template.
3. Brevo doesn't need a contact for a transactional send. Check whether it creates one
   anyway, and look for a setting that turns that off. Contacts we don't use are fine,
   but a free-plan contact cap that blocks sends is not.
4. Brevo free mail carries no Brevo branding or footer.
5. Brevo rejects, accepts or drops `List-Unsubscribe` and `List-Unsubscribe-Post`.
6. What Brevo returns when the daily quota is spent: the status and the `code`.
7. The `message-id` in a Brevo webhook matches the `messageId` from the send.
8. Brevo's webhook `auth` option: what types it accepts and how the request carries it.
9. Brevo DKIM and SPF on `mail.mailpals.net` work next to Resend's, with no record
   conflict. DMARC still passes for mail from both providers.

### Results (2026-12-14)

- Account: free plan, `sendLimit` 300 a day. SMTP relay is on.
- `mail.mailpals.net` is authenticated in Brevo with DKIM selectors `brevo1` and
  `brevo2`, a `brevo-code` TXT and `_dmarc.mail`. Resend's records are separate names
  and don't change. `mail` now has its own MX (Porkbun forwarding), because its TXT
  record turns off the `*` wildcard for that name.
- 2: pass. `htmlContent` and `textContent` in one request returned 201.
- 3: pass. The contact count stayed at 1 after the send.
- 5: pass. Gmail shows its own "Unsubscribe" link next to the sender, so
  `List-Unsubscribe` arrived.
- Inbox placement: a reminder-style test landed in the Gmail inbox. Gmail shows
  `signed-by: mail.mailpals.net` (DKIM aligned, so DMARC passes) and
  `mailed-by: gx.d.sender-sib.com` (SPF is Brevo's domain, not aligned, which is fine).
  A first test with only the word "test" in it went to spam at a Google Workspace
  address.
- 7: the send returned `<202612142101.68291545869@smtp-relay.mailin.fr>`. The events API
  finds the message by that ID. Check that the webhook `message-id` matches once the
  webhook exists.
- **Brevo rewrites every link through its click tracker** (`*.sendibt3.com`). The
  "Anonymous email tracking" setting doesn't stop it. Turning tracking off is
  Enterprise-only. Decision: keep Brevo, but last and without account mail (see
  Decisions). Mailjet goes second, if a real send confirms that `TrackClicks: "disabled"`
  keeps our links as they are.
- Still open: 4 (any Brevo footer at the bottom of the received copy), 6 (the error when
  the daily quota is spent), 8 (webhook auth), and the Mailjet checks: `TrackClicks`, branding, quota errors and webhooks.

**If Brevo fails 2, 3 or 4:** use Mailjet free (200 a day, 6,000 a month) or SMTP2GO free
(1,000 a month) instead. Only the adapter changes. **If 5 fails:** the header rule above
already covers it.

## Build

### 1. Provider layer

`app/mail_providers/`:

- `MailProviders::Base`: `deliver(mail) -> message_id`, `name`, `supports?(mail)` (header
  check). It raises `MailProviders::Refused` (nothing sent, so try the next provider,
  with `retry_at` and `quota_spent`) or lets other errors through.
- `MailProviders::Resend`: wraps today's `InternalHeaderFilteringResendMailer`. It turns
  `Resend::Error::RateLimitExceededError` into `Refused`, with quota or rate from
  `error.name` (logic moves from `ResendLimitRetry.wait_for`).
- `MailProviders::Brevo`: `POST https://api.brevo.com/v3/smtp/email` with `api-key`
  (`BREVO_API_KEY`), using `Net::HTTP` and no new gem. It sends sender, to, reply-to,
  subject, html, text and the custom headers allowed. It strips `X-Mailpals-*` the same
  way as Resend. It sets `mail.message_id` from the response.
- `FailoverDelivery`: the ActionMailer delivery method (`:failover`). It tries the
  providers in order and skips any that is spent or doesn't support the mail. It raises
  `MailProviders::AllRefused` (with the earliest `retry_at`) when none takes the mail.
  It stamps `X-Mailpals-Provider` for the observer.
- `config/initializers/mailer.rb`: register `:failover`, read `MAIL_PROVIDERS`, and
  require each enabled provider's key in production. Production
  `delivery_method = :failover`.

`ResendLimitRetry` becomes `MailLimitRetry`. It rescues `AllRefused` and waits until
`retry_at`, with the same jitter and attempt cap. `MailDeliveryJob` and
`BroadcastRecipientJob` switch to it. `BroadcastRecipientJob` rescues `AllRefused` where
it rescued the Resend error. Rename its concurrency key to `"mail-broadcast"`.

Tests: `test/mail_providers/failover_delivery_test.rb`,
`test/mail_providers/brevo_test.rb`, `test/mail_providers/resend_test.rb`. Update
`test/jobs/mail_delivery_job_test.rb` and the broadcast job test. Cover these cases:

- A Resend 429 with `daily_quota_exceeded` goes to Brevo, and Resend is marked spent
  until midnight UTC.
- A spent provider is skipped without a request.
- A read timeout from Resend raises and doesn't call Brevo.
- A Sunday note skips Brevo if step 0 says Brevo drops `List-Unsubscribe`.
- When both refuse, the job waits until the earliest `retry_at`.
- A Brevo send sets `message_id` and strips `X-Mailpals-*` headers.
- Broadcasts: `AllRefused` releases the row to pending. Any other error marks it
  failed.

### 2. Events from both providers

- Migration: `sent_emails.provider` (string, null for old rows). `SentEmailObserver`
  reads it from `X-Mailpals-Provider`.
- `SentEmail.record_event` takes a provider and only matches rows from that provider.
  Normalize Brevo's `<...>` IDs the same way on send and on event.
- `Webhooks::BrevoController` at `POST /webhooks/brevo`. Use the auth that step 0
  finds. If no signing is available, put a secret token in the path
  (`/webhooks/brevo/:token`) and compare it with `secure_compare`. Map Brevo events
  this way:
  - `delivered` → `email.delivered`
  - `opened`, `unique_opened` → `email.opened`
  - `click` → `email.clicked`
  - `hard_bounce` → `email.bounced`
  - `spam` → `email.complained`
  - `soft_bounce`, `blocked`, `deferred`, `invalid_email`, `error` → `last_event` only.
  - Ignore proxy opens.
- `bin/rails mail:brevo_webhook` creates the webhook through Brevo's API
  (`POST /v3/webhooks`), so the setup lives in the repo.
- Admin email stats get a provider column and a filter.

Tests: `test/controllers/webhooks/brevo_controller_test.rb`. Extend
`test/models/sent_email_click_test.rb` or add `sent_email_test.rb`. Cover these cases:

- A bad token gets 404 or 401.
- An event updates only the row for its provider.
- A repeat open doesn't move `opened_at`.
- An unknown event sets `last_event` only.

### 3. Notifier

`app/notifications/`:

- `Notification` (base): `user`, `deliverable?`, `email` (the mailer message, or nil),
  `push` (a `PushNotification`, or nil) and `policy`. The policy is `:push_or_email`
  (push if reachable, else email), `:both` (the newsletter gets its email and its push)
  or `:email` (account mail).
- One class per event:
  - `CommentNotification` (`:push_or_email`)
  - `ReminderNotification` (`:push_or_email`, push is nil: nudges cover it)
  - `WeeklyNoteNotification` (`:push_or_email`, push is nil)
  - `QuietIssueNotification`, `NappingNotification`, `WokenNotification`
    (`:push_or_email`)
  - `IssueDeliveredNotification` (`:both`)
- `Notifier.deliver_later(notification_class, *args, wait: nil)` queues
  `NotificationJob`. The job builds the notification when it runs, not when it's queued,
  so a reminder that waited 3 hours checks reachability as it is then. It decides the
  channel and delivers. Email goes through `deliver_now` inside the job. On `AllRefused`
  the job retries with `MailLimitRetry` and doesn't send the push again.
- `User#reachable_by_push?` has the rule from Decisions.
- `PushDeliveryJob`'s loop moves to `PushNotification#deliver_now`, which returns how
  many devices accepted it. `PushDeliveryJob` stays for `NudgePlanner` and calls
  `deliver_now`.
- New `PushNotification` constructors: `quiet_issue`, `napping`, `woken`. They use the
  crickets, napping and awake doodles. The copy follows COPY.md: the club name, then one
  line. The napping push opens the wake page.
- A push-only notification that finds no device falls back to email. A notification
  whose push is nil (reminders, the Sunday note) sends nothing to a reachable user.

Call sites move to the notifier:

- `CommentsController#create`
- `Issue#send_delivery_emails`
- `Issue#send_reminder_emails`
- `Club#handle_quiet_issue`
- `Club#wake_by`
- `WeeklyNoteJob`

`WeeklyNoteJob` sets `weekly_note_sent_at` only when an email went out. Otherwise
`covered_by_weekly_note?` would suppress a last-day reminder that nobody got.
`UserMailer`, `AdminMailer` and broadcasts don't change: they aren't member events, and
the `:email` policy would add nothing.

Tests: `test/notifications/notifier_test.rb`, one test file per notification class, and
`test/models/user_test.rb` for `reachable_by_push?`. Update
`test/models/push_notification_test.rb`, `test/jobs/push_delivery_job_test.rb` and
`test/jobs/weekly_note_job_test.rb`. Cover these cases:

- A reachable user gets the comment push and no email.
- An unreachable user gets the comment email.
- A reachable user whose subscriptions all expire during the send gets the email.
- The newsletter goes to everyone by email, and also by push to reachable users.
- A reachable user gets no reply reminder and no Sunday note, and
  `weekly_note_sent_at` stays nil.
- Someone who last opened the app 31 days ago gets email.
- A comment on your own answer sends nothing.
- A paused club or an inactive member sends nothing on any channel.
- `AllRefused` retries the email without a second push.

### 4. Docs

- AGENTS.md:
  - The "new event" rule (item 4) becomes "add a `Notification` class and send it with
    `Notifier`".
  - Add the reachability rule, the provider order and the env vars.
- README: add `MAIL_PROVIDERS`, `BREVO_API_KEY` and the Brevo webhook token next to the
  Resend ones.
- `.kamal/secrets` and the deploy workflow: add the Brevo secrets.

## Status (2026-12-14)

- Steps 1 and 2 are built: Resend, then Mailjet, then Brevo, with Mailjet and Brevo
  webhooks. Both webhooks use a secret token in the URL (`MAIL_WEBHOOK_TOKEN`). Brevo's
  `auth` option isn't documented well enough to rely on, and Mailjet has no signing.
  `bin/rails mail:webhooks` registers them.
- Quota codes: Mailjet documents none. Brevo documents `not_enough_credits` (and 402).
  Until a real cap shows up in the logs, an unknown refusal fails over for that one email
  and doesn't mark the provider spent.
- Shipped in #182 (failover and webhooks), then monitoring in #183: Solid Errors at
  `/admin/errors`, `MailProviders::Monitor`, and `AdminAlert` (email and push to admins).
- Step 3 is built: `Notifier` and the `Notification` classes in `app/notifications`.
  Comments, the newsletter, reminders, the Sunday note, quiet issues, naps and wake-ups
  all go through it. Reminders and the Sunday note send nothing to members we reach by
  push, because the paced nudges cover them.

## Order

Step 0, then 1, then 2 and 3 in either order, then 4. Step 1 alone fixes late mail. Step
3 alone cuts most of the volume. Ship each on its own.

## Risks

- **Members miss news because a push didn't show.** The 30-day rule and the email
  fallback when no device accepts reduce this. Watch comment replies and answer rates
  after step 3 ships.
- **Brevo deliverability on a new account is unknown.** Resend stays first, so Brevo
  carries only the overflow. Watch bounce and complaint rates by provider.
- **Fewer emails make the volume problem disappear**, and Brevo then carries almost
  nothing. Keep it anyway: the cost is $0 and it covers a Resend outage.

## Later

- A member setting to get email as well as pushes.
- A log of push sends for each user (today only nudges are logged).
- Cloudflare Email Service if its free plan ever allows any recipient.
