---
title: Platform Admin Dashboard - Plan
type: feat
date: 2026-12-09
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Platform Admin Dashboard - Plan

## Goal Capsule

- **Objective:** The platform owner can see and manage everything on MailPals from one place: users, clubs, issues, sent email, usage, the question bank, background jobs and marketing broadcasts. Every admin action leaves an audit record.
- **Means:** A server-rendered `/admin` namespace on the existing Rails stack, gated by an env-driven admin list plus token-confirmed email (KTD1, KTD2).
- **Authority:** Product Contract Rs win on behavior. KTDs win on mechanism. Units override neither.
- **Execution profile:** One pull request. Units land as separate commits in dependency order.
- **Stop conditions:** Stop and report if the admin gate cannot fail closed, if user deletion cannot run without orphaning or crashing, or if a broadcast can reach a recipient twice.
- **Who finishes:** `ce-work` implements. LFG reviews, commits, pushes and opens the PR. The owner merges and sets `ADMIN_EMAILS` in GitHub.

---

## Product Contract

### Summary

Add a full admin console at `/admin` for platform admins. It has an overview with usage charts, management screens for users, clubs, members, issues and the question bank, a sent-email log, a marketing broadcast tool with segments and opt-out, a link into the existing jobs dashboard, and an audit log. Admin identity comes from the `ADMIN_EMAILS` env var, which the deploy workflow passes from GitHub to the containers. The three hardcoded admin checks go away.

### Problem Frame

The owner has no single view of the platform. Today an admin check is a hardcoded email in three places, impersonation is a CSRF-able GET that overwrites the admin's own session, and the only marketing tool is a rake task that emails every user the newest markdown file with no record, no opt-out and no rate-limit handling. Nothing records which emails went out. Deleting a user with content crashes on foreign keys. Any signed-in user can edit the global question bank. The owner needs visibility and control without a console session on the server.

### Key Decisions

- **Admin list comes from `ADMIN_EMAILS`, set in GitHub and passed through Kamal.** The user asked for it. Governs R1, R2, R3.
- **Admin access also requires a token-confirmed email.** Signup and OAuth mark accounts verified without proof, so a listed email with no account could be claimed by anyone. Governs R2.
- **Broadcasts replace `FeatureUpdateService`.** One DB-backed path with history and opt-out instead of two. Governs R20, R25.
- **User delete removes the user's content.** Anonymizing content would need a placeholder user and changes to every view that shows authors. Governs R9.

### Requirements

**Access and audit**

- R1. A user is an admin when their email is in the comma-separated, case-insensitive `ADMIN_EMAILS` list. An empty or missing value means nobody is an admin.
- R2. An admin whose email has not been confirmed by token sees a page under `/admin` that sends them a confirmation link, and no admin data. A later email change removes confirmation.
- R3. Non-admins, and signed-out visitors, get redirected away from every `/admin` route and from `/jobs`.
- R4. Every state-changing admin action writes an audit record: admin, action, target, details, IP and time. The audit log is browsable and filterable by admin, action and target type.

**Overview and analytics**

- R5. The overview shows totals and 7-day and 30-day deltas for users, clubs (active and paused), issues sent, answers, comments and emails sent, plus failed jobs.
- R6. The overview charts daily counts over a selectable 30, 90 or 365-day window for signups, issues sent, answers, comments and emails sent.
- R7. A system page shows Rails env, app revision, admin count, Resend configuration state, database sizes and queue counts.

**Users**

- R8. Admins can search users by name, email or username, sort, and page through them. A user page shows profile, memberships, sessions, auth events, emails sent to them and audit history.
- R9. Admins can edit a user's name, email, username, timezone, verified flag and marketing opt-out. They can revoke all sessions, send a password reset, and delete the user with their memberships, answers, comments and sessions.
- R10. Deleting the sole owner of a club is blocked until the club gets another owner or is deleted.
- R11. Admins can impersonate a user by POST. The admin's own session survives. A banner shows during impersonation with a control that returns the admin to their own session. Start and stop are audited.
- R12. Admins cannot delete or impersonate themselves.

**Clubs, members and issues**

- R13. Admins can list, search and view clubs with members and issues. They can edit title, description, active state, theme, timezone and delivery settings, and delete a club.
- R14. Admins can change a member's role and remove a member, within the existing one-owner rule.
- R15. Admins can view an issue with its questions and answers, deliver an unsent issue now, and resend delivery emails for a sent issue.

**Email**

- R16. Every email the app sends is logged with mailer, action, recipient, subject, user, broadcast when one applies, Resend message ID and time.
- R17. The email log is filterable by mailer, recipient and date, and shows daily volume and counts per mailer. An entry page can fetch the current Resend delivery status on demand.

**Marketing**

- R18. Each user has a marketing opt-out. Every broadcast email carries a one-click unsubscribe link and `List-Unsubscribe` headers. The unsubscribe endpoint needs no sign-in.
- R19. Admins compose a broadcast with subject and markdown body, pick a segment, preview the rendered email, see the recipient count, and send a test to themselves.
- R20. Segments: all users, users in at least one active club, club owners and admins, users signed in within N days, and users in no club. Opted-out users are always excluded.
- R21. Sending a broadcast needs a typed confirmation. Each recipient gets at most one copy, even after a double click, a retry or a crash.
- R22. Broadcast history shows status (draft, sending, sent, failed), segment, counts of recipients, sent and failed, and per-recipient status. A failed or stalled broadcast can resume and sends only to the recipients still pending.

**Question bank and jobs**

- R23. Admins can list, filter by category, create, edit and delete bank questions. The existing club-nested question routes become admin-only.
- R24. The admin nav links to the jobs dashboard at `/jobs`, which stays reachable for admins after a `mission_control-jobs` upgrade.

**Retirement**

- R25. `FeatureUpdateService`, its rake task and `UserMailer#platform_updates` are removed. Public `/updates` pages stay.

### Scope Boundaries

- Admin roles or tiers beyond one admin level are out. The env list is the only grant.
- Editing answer or comment content is out. Admins view and delete via user or club delete.
- Creating issues or clubs from admin is out. `Issue#set_defaults` calls a missing `Club#frequency_in_days`, so admin issue creation would crash.
- Open and click tracking and bounce webhooks are out. Status comes from an on-demand Resend fetch (R17).
- Scheduled broadcasts are out. Sends are immediate.
- CSV export is out.

#### Deferred to Follow-Up Work

- Resend webhook receiver for delivery, bounce and complaint events, which needs a signing secret that does not exist yet.
- Fix `Issue#set_defaults` (`club.frequency_in_days`, `club.delivery_time_in_hours` do not exist on `Club`).
- Replace the O(all jobs) scan in `Issue#remove_all_jobs_for_issue`.
- Authorization gaps in `MembersController#destroy` and `#resend_invitation`.

#### Considered and not built

- A JS chart library. Server-rendered SVG bars cover the six series with no new pin. Revisit if admins need hover detail.
- A pagination gem. One small concern covers the admin tables. Revisit if public pages need pagination.
- Per-recipient retry beyond `retry_on` for rate limits. A resume action (R22) covers stalled sends, and the admin sees failed counts.
- Caching metrics series. Live queries are fast at current volume. Revisit if overview load time becomes noticeable.
- Re-checking `ADMIN_EMAILS` in a second layer such as policies. One gate in the admin base controller covers every admin route and `/jobs`.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **`User#admin_email?` checks the `ADMIN_EMAILS` list; `User#admin?` is `admin_email?` plus `email_confirmed_at`.** The env value is parsed per call (split on commas, strip, downcase) so tests can set it per case and dotenv in dev does not leak a boot-time value. A new `users.email_confirmed_at` column is set only by `Identity::EmailVerificationsController#show` (token proof) and cleared when email changes. The user asked for an env-var admin list. Planning challenged it once: research found that signup and OAuth set `verified: true` without proof, so a bare email match lets anyone who registers a listed, unclaimed email become admin. The env list stays, with this confirmation added. Existing hardcoded checks in `AdminController`, `User#super_admin?` and `ImpersonationsController` are removed.
- KTD2. **`ADMIN_EMAILS` reaches the container as a clear env var rendered by ERB in `config/deploy.yml`.** The value is not secret, so `env.clear` with `<%= ENV["ADMIN_EMAILS"] %>` plus one line in the workflow job env (`vars.ADMIN_EMAILS`) is enough. This is two edits instead of four through `.env` and `.kamal/secrets`. Kamal renders `deploy.yml` through ERB. Local dev sets it in the gitignored `.env`. The PR body tells the owner to create the GitHub repository variable.
- KTD3. **`AdminController` stays as the single base class and moves its gate to `User#admin?`.** Admin controllers live under `app/controllers/admin/` as `Admin::*Controller < AdminController`. `/jobs` keeps `base_controller_class = "AdminController"`. Set `config.mission_control.jobs.http_basic_auth_enabled = false` only when the loaded gem version is 1.0 or later, so a 1.x upgrade does not add a second lock. The pinned 0.5.0 has no such accessor and its engine raises `NoMethodError` at boot on unknown keys. The gate runs the normal `authenticate` (it currently skips it), then redirects users who fail `admin_email?` away, then routes users who pass `admin_email?` but fail `admin?` to the confirmation page. Redirects use `main_app.` route helpers (`main_app.root_path`, `main_app.sign_in_path`, `main_app.admin_confirmation_path`), because inside Mission Control's isolated engine a bare `root_path` resolves to `/jobs/`. The gate does its own sign-in redirect instead of the inherited `authenticate`.
- KTD4. **Audit records go in a new `admin_actions` table** (admin user, action string, polymorphic target, JSON details, IP, user agent, created_at). An `audit!(action, target, details = {})` helper on `AdminController` writes it. Every state-changing admin action calls it. `Event` stays the per-user auth log.
- KTD5. **Impersonation keeps the admin's session ID in the Rails session.** Start: POST `/admin/users/:id/impersonation`, create a target session, store `session[:admin_session_id]` and `session[:impersonation_session_id]`, swap the cookie. Stop: DELETE `/impersonation`, which restores the admin cookie only when `Current.session.id` equals the stored impersonation session ID. Otherwise it clears both keys and signs out. Sign-out (`SessionsController#destroy`) clears both keys. The banner renders from `application.html.erb` only when `session[:impersonation_session_id]` equals `Current.session.id`. The stop route lives outside the admin gate because the current user is the target. It only acts when the stored session belongs to an admin. The old GET route and `ImpersonationsController` are deleted. The dev-only `MasqueradesController` stays.
- KTD6. **Sent mail is logged by an ActionMailer observer into `sent_emails`.** The observer runs after delivery and reads `mail.message_id`, which resend-ruby 0.14 sets to the Resend ID. Mailer class and action, user ID and broadcast ID come from custom `X-Mailpals-*` headers that `ApplicationMailer` sets and that mailers set where they know the user. resend-ruby 0.14 forwards only the `headers:` hash passed to `mail(...)`, not ordinary header fields, so these internal headers never reach recipients and need no stripping. Recipient and subject come from the message. On-demand status uses `Resend::Emails.get`.
- KTD7. **Broadcast idempotency comes from per-recipient rows and an atomic status claim.** `broadcasts` (subject, body, segment, segment param, status, counts, created_by, started_at, recipients_built_at, finished_at) and `broadcast_recipients` (broadcast, user, status pending/sending/sent/failed/skipped/unknown, error, sent_at, updated_at), with a unique index on (broadcast_id, user_id). Send claims draft to sending with one conditional `UPDATE`. A zero-row result means another request won. `BroadcastDeliveryJob` inserts recipients with `insert_all` (unique index ignores duplicates) and enqueues one `BroadcastRecipientJob` per pending row. Rows also have a `sending` state. The recipient job claims its row with a conditional `UPDATE ... SET status = 'sending' WHERE id = ? AND status = 'pending'` and returns when zero rows change, so a double enqueue or a resume while jobs wait sends once. It skips opted-out users (row `skipped`), delivers synchronously with `deliver_now`, then marks the row `sent`. A rate-limit error, which means Resend accepted nothing, puts the row back to `pending` before `retry_on` re-raises. Any other error, including 5xx and timeouts where Resend may have accepted the message, marks it `failed` and is not retried. `insert_all` finishes, and `broadcasts.recipients_built_at` is set, before any recipient job is enqueued. Resume first moves any `sending` row older than 10 minutes to a terminal `unknown` state, counted separately and never resent, which keeps R21's at-most-once promise. It re-runs recipient creation only when `recipients_built_at` is nil (a crash between claim and row creation), so users who joined the segment later are not added. It then enqueues only `pending` rows and runs finalize. Finalize waits only on `pending` and fresh `sending` rows, and moves the broadcast to sent, or to failed when no row was sent.
- KTD8. **Resend rate limits are handled with Solid Queue concurrency limits plus `retry_on`.** `BroadcastDeliveryJob` staggers recipient jobs (`set(wait: index * 0.6.seconds)`) so broadcast traffic stays under Resend's per-second limit and leaves room for transactional mail. `BroadcastRecipientJob` also uses `limits_concurrency to: 2, key: "resend-broadcast"` and `retry_on` Resend's rate-limit error only (`Resend::Error::RateLimitExceededError`) with polynomial backoff and a bounded attempt count. A final failure marks the row failed with the message. This keeps one job per recipient, so the observer logs each email and status stays per row.
- KTD9. **Broadcast markdown is rendered and then passed through Rails `sanitize`.** The shared `markdown()` helper returns raw HTML as `html_safe`, so it is unsafe for admin-authored input shown in the admin UI and in mail. Broadcast rendering uses a separate helper that sanitizes with an allowlist of formatting tags and `href`.
- KTD10. **Marketing opt-out is a `users.marketing_opted_out_at` timestamp with a non-expiring `generates_token_for :marketing_unsubscribe`.** The public `GET /unsubscribe/marketing/:token` shows a confirm page. `POST` to the same path opts out. That POST also serves RFC 8058 one-click (`List-Unsubscribe-Post: List-Unsubscribe=One-Click`), so it skips CSRF verification and needs no sign-in.
- KTD11. **Analytics are live aggregate queries grouped by day.** The volumes (one SQLite DB, low thousands of rows) do not justify a snapshot table. `Admin::Metrics` returns totals, deltas and zero-filled daily series. The view renders bars as inline SVG. No caching.
- KTD12. **User delete is a model fix, not a service.** Add `Member has_many :answers, :comments, dependent: :destroy` and the inverse hidden-member association (`hidden_id`) with `dependent: :destroy`. That makes both `User#destroy` and `Club#destroy` work and repairs `User has_many :answers, through: :members`. The sole-owner block (R10) lives on the admin delete action, not as a model callback, so club owners keep their own flows.
- KTD13. **Admin tables use a small `Admin::Paginatable` concern and an allowlisted sort.** Sort column and direction come from an allowlist map, never interpolated from params, which keeps Brakeman clean.

### High-Level Technical Design

Access gate:

```mermaid
flowchart TB
  R[Request to /admin or /jobs] --> A{Signed in?}
  A -->|no| S[Redirect to sign in]
  A -->|yes| B{Email in ADMIN_EMAILS?}
  B -->|no| H[Redirect to root with alert]
  B -->|yes: admin_email?| C{email_confirmed_at set?}
  C -->|no| V[Admin confirm-email page]
  C -->|yes| OK[Admin controller action]
```

Broadcast lifecycle:

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> draft: edit / preview / test send
  draft --> sending: confirm send (atomic claim)
  sending --> sent: no pending rows, some sent
  sending --> failed: no pending rows, none sent
  sending --> sending: resume (re-enqueue pending)
  failed --> sending: resume
  sent --> [*]
```

Broadcast send pipeline:

```mermaid
sequenceDiagram
  participant Admin
  participant BC as Admin::BroadcastsController
  participant DJ as BroadcastDeliveryJob
  participant RJ as BroadcastRecipientJob
  participant M as BroadcastMailer
  participant O as SentEmailObserver
  Admin->>BC: POST send (typed confirm)
  BC->>BC: UPDATE status draft->sending (0 rows = already sending)
  BC->>DJ: perform_later(broadcast_id)
  DJ->>DJ: insert_all recipients from segment
  DJ->>RJ: perform_later per pending row
  RJ->>RJ: skip unless pending and not opted out
  RJ->>M: deliver_now
  M-->>O: delivered_email
  O->>O: insert sent_emails row
  RJ->>RJ: mark row sent / failed, finalize broadcast when none pending
```

### Output Structure

```text
app/controllers/admin_controller.rb            (rewritten gate)
app/controllers/admin/
  dashboard_controller.rb  system_controller.rb  confirmations_controller.rb
  users_controller.rb  user_sessions_controller.rb  impersonations_controller.rb
  clubs_controller.rb  members_controller.rb  issues_controller.rb
  sent_emails_controller.rb  broadcasts_controller.rb  questions_controller.rb
  audit_logs_controller.rb
app/controllers/concerns/admin/paginatable.rb
app/controllers/impersonation_exits_controller.rb
app/controllers/marketing_unsubscribes_controller.rb
app/models/admin_action.rb  sent_email.rb  broadcast.rb  broadcast_recipient.rb
app/models/admin/metrics.rb  app/models/broadcast/segment.rb
app/mailers/broadcast_mailer.rb  app/mailers/sent_email_observer.rb
app/jobs/broadcast_delivery_job.rb  broadcast_recipient_job.rb
app/views/layouts/admin.html.erb
app/views/admin/**                             (one folder per controller, shared/_nav, _chart, _pagination, _stat)
app/views/broadcast_mailer/broadcast.{html,text}.erb
app/views/marketing_unsubscribes/show.html.erb
test/test_helpers/session_test_helper.rb
test/controllers/admin/*_test.rb  test/models/*_test.rb  test/jobs/*_test.rb  test/mailers/*_test.rb
```

### Assumptions

- The owner's production account for `yosefserkez@gmail.com` exists. After deploy the owner clicks one confirmation email to unlock `/admin`, because no existing account has `email_confirmed_at`.
- Segment "signed in within N days" uses `sessions.created_at`. Sign-in creates a session, so this approximates activity.
- Database size on the system page comes from SQLite file sizes on disk for each configured database.
- Admin UI follows the existing Tailwind tokens and `.button`/`.input`/`.frame` classes, with a wider standalone layout.
- The test DB gets Solid Queue tables (load `db/queue_schema.rb` into the test database, or stub `Issue#jobs_for_issue` in the tests that touch delivery). The implementer picks whichever works with the existing `database.yml`.

### Sequencing

U1 first (gate, test helpers). U2 (audit) before any state-changing admin action. U3 (layout, overview) before the screens that hang off its nav. U12 (model delete fix) before U4's delete. U8 (opt-out) and U7 (sent-email log) before U9 (broadcasts). Other units can follow in any order.

---

## Implementation Units

| U-ID | Title | Key files | Depends on |
|---|---|---|---|
| U1 | Admin identity, gate and env plumbing | `app/models/user.rb`, `app/controllers/admin_controller.rb`, `config/deploy.yml`, `.github/workflows/deploy.yml` | none |
| U2 | Audit log | `app/models/admin_action.rb`, `app/controllers/admin/audit_logs_controller.rb` | U1 |
| U3 | Admin layout, overview analytics and system page | `app/views/layouts/admin.html.erb`, `app/models/admin/metrics.rb` | U1 |
| U12 | Member content associations for safe deletes | `app/models/member.rb` | none |
| U4 | User management | `app/controllers/admin/users_controller.rb` | U2, U3, U8, U12 |
| U5 | Impersonation rebuild | `app/controllers/admin/impersonations_controller.rb`, `app/controllers/impersonation_exits_controller.rb` | U2, U4 |
| U6 | Clubs, members and issues management | `app/controllers/admin/clubs_controller.rb`, `issues_controller.rb`, `members_controller.rb` | U2, U3, U12 |
| U7 | Sent-email log | `app/models/sent_email.rb`, `app/mailers/sent_email_observer.rb` | U3 |
| U8 | Marketing opt-out | `app/controllers/marketing_unsubscribes_controller.rb` | U1 |
| U9 | Broadcasts | `app/models/broadcast.rb`, `app/jobs/broadcast_*_job.rb`, `app/mailers/broadcast_mailer.rb` | U2, U7, U8 |
| U10 | Question bank admin and lock-down | `app/controllers/admin/questions_controller.rb`, `app/controllers/questions_controller.rb` | U2, U3 |
| U11 | Retire FeatureUpdateService | `app/services/feature_update_service.rb`, `lib/tasks/feature_update.rake` | U9 |

### U1. Admin identity, gate and env plumbing

**Goal:** One env-driven admin check, fail-closed, covering `/admin` and `/jobs`, with a confirm-email path.

**Requirements:** R1, R2, R3, R12 (self-guard helper), R24. KTD1, KTD2, KTD3.

**Dependencies:** None.

**Files:**
- Create: migration adding `users.email_confirmed_at`
- Modify: `app/models/user.rb` (`admin_email?`, `admin?`, `self.admin_emails`, clear `email_confirmed_at` on email change, remove `super_admin?`)
- Modify: `app/controllers/admin_controller.rb`
- Modify: `app/controllers/identity/email_verifications_controller.rb` (set `email_confirmed_at` with `verified`)
- Create: `app/controllers/admin/confirmations_controller.rb`, `app/views/admin/confirmations/show.html.erb`
- Modify: `config/routes.rb` (`namespace :admin`, root `admin/dashboard#show`)
- Modify: `config/application.rb` (`http_basic_auth_enabled = false`, guarded on gem version 1.0+)
- Modify: `config/deploy.yml` (`env.clear` ERB line), `.github/workflows/deploy.yml` (job env `ADMIN_EMAILS: ${{ vars.ADMIN_EMAILS }}`)
- Delete: `app/controllers/impersonations_controller.rb` and its GET route (replaced in U5)
- Create: `test/test_helpers/session_test_helper.rb` (sign in by POST to `sign_in_path`, `with_admin_emails` helper that sets and restores ENV), include it in `test/test_helper.rb`
- Test: `test/models/user_admin_test.rb`, `test/controllers/admin/access_test.rb`

**Approach:**
- `AdminController` keeps its own sign-in check and adds `require_admin` per KTD3. Users who fail `admin_email?` redirect to `main_app.root_path` with an alert. Users who pass `admin_email?` but fail `admin?` redirect to `main_app.admin_confirmation_path`. `Admin::ConfirmationsController` skips only the confirmation check and offers a button that POSTs to the existing `identity_email_verification_path`.
- `AdminController` uses `layout "admin"` and exposes `current_admin`.
- Add a `.env.example` line if the repo has one. Otherwise note the variable in the PR body.

**Patterns to follow:** `ApplicationController#authenticate`, `Identity::EmailVerificationsController`.

**Test scenarios:**
- `ADMIN_EMAILS="a@x.com, B@x.com"`, user `b@x.com` with `email_confirmed_at` set: `admin?` is true.
- Same user, `email_confirmed_at` nil: `admin?` is false.
- `ADMIN_EMAILS` unset or empty string: `admin?` is false for every user.
- Admin changes their email: `email_confirmed_at` becomes nil and `admin?` is false.
- Token verification via `Identity::EmailVerificationsController#show` sets `email_confirmed_at`.
- Signed-out GET `/admin` redirects to sign in. Signed-in non-admin GET `/admin` redirects to root. Listed unconfirmed user gets the confirmation page. Confirmed admin gets 200.
- Signed-out GET `/jobs` redirects to `/sign_in`. Non-admin GET `/jobs` redirects to `/`. Listed unconfirmed user on `/jobs` reaches `/admin/confirmation`.
- The app boots with the pinned `mission_control-jobs` 0.5.0 (the guarded config line does not raise).
- GET `/impersonate/1` is no longer routable.

**Verification:** Admin tests pass. `bin/rails routes` shows no GET impersonation route. `config/deploy.yml` renders `ADMIN_EMAILS` from ENV.

### U2. Audit log

**Goal:** Record and browse every state-changing admin action.

**Requirements:** R4. KTD4.

**Dependencies:** U1.

**Files:**
- Create: migration `admin_actions`, `app/models/admin_action.rb`
- Modify: `app/controllers/admin_controller.rb` (`audit!`)
- Create: `app/controllers/admin/audit_logs_controller.rb`, `app/views/admin/audit_logs/index.html.erb`
- Test: `test/models/admin_action_test.rb`, `test/controllers/admin/audit_logs_controller_test.rb`

**Approach:** The target is polymorphic and optional. Details hold a JSON snapshot that survives target deletion, such as the email of a deleted user. `admin_user_id` is a plain integer with no foreign key, so the audit trail outlives the admin's account. The index filters by action, target type and admin, and is paginated (U3 concern).

**Test scenarios:**
- `audit!("user.update", user, changes)` creates a row with admin ID, IP, action, target and details.
- Audit row persists after the target user is deleted, and the index still renders it with the snapshot label.
- Index filtered by `action=user.delete` shows only matching rows.
- Non-admin cannot GET the audit log.

**Verification:** Every later unit's state-changing test asserts an audit row.

### U3. Admin layout, overview analytics and system page

**Goal:** A wide admin shell with sidebar nav, an overview with KPIs and charts, and a system page.

**Requirements:** R5, R6, R7, R24. KTD11, KTD13.

**Dependencies:** U1.

**Files:**
- Create: `app/views/layouts/admin.html.erb` (copy `<head>` and flash frame from `application.html.erb`, full width, sidebar)
- Create: `app/views/admin/shared/_nav.html.erb`, `_stat.html.erb`, `_bar_chart.html.erb`, `_pagination.html.erb`
- Create: `app/controllers/concerns/admin/paginatable.rb`
- Create: `app/models/admin/metrics.rb`
- Create: `app/controllers/admin/dashboard_controller.rb`, `app/controllers/admin/system_controller.rb` and views
- Test: `test/models/admin/metrics_test.rb`, `test/controllers/admin/dashboard_controller_test.rb`

**Approach:**
- Nav items: Overview, Users, Clubs, Issues, Emails, Broadcasts, Questions, Audit log, System, Jobs (`/jobs`). Reuse `current_active_page`. Check each lucide icon exists in `app/assets/svg/icons/lucide/outline/` before use (no `chart-*` icons ship).
- Metrics: totals, `created_at` counts for 7 and 30 days, and daily series grouped by `date(created_at)` and zero-filled. Issues sent use `sent_at`. Emails use `sent_emails` once U7 lands; until then the series is empty. Failed jobs count reads `SolidQueue::FailedExecution` and rescues when the queue tables are absent.
- Overview order: an attention strip first (failed jobs, with warning styling only when above 0), then the stat row, then the charts with signups and issues sent first. An all-zero chart shows a short empty-state line.
- Chart partial: inline SVG bars with axis labels for max and dates, titled, and accessible via `<title>` per bar.
- System page: `Rails.env`, revision from `ENV["KAMAL_VERSION"]` or the `REVISION` file when present, `User.admin_emails.size`, `Resend.api_key.present?`, file sizes of configured SQLite DBs, and Solid Queue ready/scheduled/failed counts.

**Test scenarios:**
- Metrics with 3 users created today and 1 created 40 days ago: total 4, 30-day delta 3.
- Daily series for a 30-day window returns 30 points, zero-filled for empty days.
- Issues-sent series counts by `sent_at`, not `created_at`.
- Dashboard GET with `window=90` renders 90-point charts. An invalid window falls back to 30.
- Paginatable: page 2 with per-page 25 over 30 rows returns 5 rows. A sort param outside the allowlist falls back to default.

**Verification:** Overview renders with seeded dev data. No new importmap pin.

### U12. Member content associations for safe deletes

**Goal:** `User#destroy` and `Club#destroy` succeed for users and clubs with answers, comments and hidden-member rows.

**Requirements:** R9, R13. KTD12.

**Dependencies:** None.

**Files:**
- Modify: `app/models/member.rb` (`has_many :answers, dependent: :destroy`, `has_many :comments, dependent: :destroy`, inverse hidden association on `hidden_id` with `dependent: :destroy`)
- Test: `test/models/member_test.rb`, `test/models/user_test.rb`

**Approach:** Destroy order matters: comments on a member's answers belong to other members and go with the answer through `Answer has_many :comments, dependent: :destroy`. Check that an issue's `before_destroy` job lookup does not break club deletes in tests (see Assumptions).

**Execution note:** Start with a failing model test that destroys a user who has an answer, a comment and both sides of a hidden-member pair.

**Test scenarios:**
- User with one membership, one answer that has another member's comment, one own comment and both hider and hidden rows: `destroy` succeeds and removes all those rows.
- `user.answers` returns the user's answers through members.
- Club with members who have answers: `club.destroy` succeeds.

**Verification:** No `ActiveRecord::InvalidForeignKey` in the scenarios above.

### U4. User management

**Goal:** Search, view, edit, revoke, reset and delete users.

**Requirements:** R8, R9, R10, R12. KTD4, KTD12, KTD13.

**Dependencies:** U2, U3, U8, U12.

**Files:**
- Create: `app/controllers/admin/users_controller.rb` (index, show, edit, update, destroy, `send_password_reset` member action)
- Create: `app/controllers/admin/user_sessions_controller.rb` (destroy all sessions for a user)
- Create: `app/views/admin/users/{index,show,edit}.html.erb`
- Test: `test/controllers/admin/users_controller_test.rb`

**Approach:**
- Search uses `LIKE` on name, email and username, with a bound parameter. Allowlisted sorts: created_at, email, name.
- Show page sections: profile, memberships with role and club link, sessions with UA/IP and revoke, recent events, last 50 sent emails (once U7 lands), audit rows targeting the user.
- Update permits name, email, username, timezone, verified and the opt-out toggle (sets or clears `marketing_opted_out_at`, column from U8). Email change by admin follows the model callbacks, which clear `email_confirmed_at`.
- Revoke uses `sessions.destroy_all` so `signed_out` events fire. It uses a simple confirm (no typed input).
- Password reset reuses `UserMailer.with(user:).password_reset.deliver_later`.
- Destroy guards: refuse self-delete (R12), and refuse when the user is the only owner of any club (R10). List those clubs in the alert with links. Destroy requires typed confirmation of the email via the existing `shared/_modal` `required_input` pattern. Audit with an email snapshot.

**Test scenarios:**
- Index `q=ali` matches by name, email and username, case-insensitive.
- Update email and name: saved, audit row with changes, flash notice.
- Update with an invalid email: re-renders with errors, no audit row.
- Revoke sessions: user's session count becomes 0, a `signed_out` event exists per session, audit row.
- Send password reset enqueues the mailer and writes an audit row.
- Delete a user with content (U12 setup): user gone, audit row has email snapshot.
- Delete a user who has `sent_emails` and `broadcast_recipients` rows: delete succeeds, `sent_emails.user_id` becomes null, recipient rows are removed.
- Delete the only owner of a club: blocked with alert naming the club, user remains.
- Admin deletes self: blocked.

**Verification:** All user admin flows work against dev data.

### U5. Impersonation rebuild

**Goal:** Safe, audited impersonation with a way back.

**Requirements:** R11, R12. KTD5.

**Dependencies:** U2, U4.

**Files:**
- Create: `app/controllers/admin/impersonations_controller.rb` (create)
- Create: `app/controllers/impersonation_exits_controller.rb` (destroy, outside the admin gate)
- Create: `app/views/shared/_impersonation_banner.html.erb`, render it in `app/views/layouts/application.html.erb`
- Modify: `config/routes.rb` (`post "admin/users/:user_id/impersonation"`, `delete "impersonation"`)
- Modify: `app/controllers/sessions_controller.rb` (clear both impersonation keys on sign-out)
- Test: `test/controllers/admin/impersonations_controller_test.rb`

**Approach:** Create: refuse self, store `session[:admin_session_id] = Current.session.id`, create the target session, store its ID in `session[:impersonation_session_id]`, set the cookie, audit `user.impersonate.start`, redirect to root. Exit (KTD5): require `Current.session.id` to equal the stored impersonation ID, load the stored admin session, confirm its user is still `admin?`, destroy the current target session, restore the cookie to the admin session, clear the key, audit `user.impersonate.stop` (written with the admin as actor), redirect to the admin user page. When the stored session is gone or no longer admin, sign out fully.

**Test scenarios:**
- Admin POSTs impersonation: current user becomes the target, banner visible on `/clubs`, audit row.
- Exit: current user is the admin again, the target session row is destroyed, audit row.
- Non-admin POSTs impersonation: redirected, no session created.
- Exit with no stored admin session: no-op redirect to root.
- Stored admin session belongs to a user no longer in `ADMIN_EMAILS`: exit signs out instead of restoring.
- Admin impersonates self: blocked.
- Admin signs out while impersonating, another user signs in on the same browser: no banner, and exit does not restore the admin session.

**Verification:** Manual round trip in dev keeps the admin signed in after exit.

### U6. Clubs, members and issues management

**Goal:** Admin views and controls over clubs, memberships and issue delivery.

**Requirements:** R13, R14, R15. KTD4, KTD13.

**Dependencies:** U2, U3, U12.

**Files:**
- Create: `app/controllers/admin/clubs_controller.rb` (index, show, edit, update, destroy)
- Create: `app/controllers/admin/members_controller.rb` (update role, destroy)
- Create: `app/controllers/admin/issues_controller.rb` (index, show, `deliver` member action)
- Create: views under `app/views/admin/clubs`, `admin/issues`
- Test: `test/controllers/admin/clubs_controller_test.rb`, `members_controller_test.rb`, `issues_controller_test.rb`

**Approach:**
- Clubs index uses the existing `with_member_count` and `with_next_delivery` scopes, filters active or paused, and searches by title. Update permits title, description, active, theme, timezone, delivery frequency, day and time. Model callbacks handle pause and activate.
- Member role change goes through the model so the `ensure_one_owner` validation applies. Surface its error.
- Issues index lists upcoming and sent issues across clubs. Show lists questions with answer counts and answers by member. `deliver` mirrors `IssuesController#deliver`: unsent calls `issue.deliver`, sent calls `issue.send_delivery_emails`. Each action writes an audit row.
- Destroying a club requires typed confirmation of the club title. Deliver and resend use a confirm modal that names the club and the recipient count. Member removal uses a simple confirm.

**Test scenarios:**
- Club update to `active: false` pauses and writes an audit row.
- Club destroy with members who have answers succeeds (U12) and writes an audit row.
- Role change demoting the only owner fails with the validation message, and role is unchanged.
- Member removal deletes the member and writes an audit row.
- Deliver on an unsent issue sets `sent_at` and enqueues deliveries to active members.
- Deliver on a sent issue re-enqueues delivery emails and leaves `sent_at` unchanged.

**Verification:** Admin club and issue screens render with dev data, and delivery triggers enqueue mail.

### U7. Sent-email log

**Goal:** Every outgoing email is recorded and browsable, with stats and on-demand status.

**Requirements:** R16, R17. KTD6.

**Dependencies:** U3.

**Files:**
- Create: migration `sent_emails` (mailer, action, to, subject, user_id nullable with `on_delete: :nullify`, broadcast_id nullable, message_id, created_at, with indexes on created_at, user_id, broadcast_id, mailer)
- Create: `app/models/sent_email.rb`, `app/mailers/sent_email_observer.rb`, register it in `config/initializers/mailer.rb`
- Modify: `app/mailers/application_mailer.rb` (default `X-Mailpals-Mailer`/`X-Mailpals-Action` headers via an `after_action`, user ID header where known)
- Modify: `app/mailers/user_mailer.rb`, `issue_mailer.rb`, `comment_mailer.rb` (set the user header)
- Create: `app/controllers/admin/sent_emails_controller.rb` (index, show, `refresh_status`), views
- Test: `test/mailers/sent_email_observer_test.rb`, `test/controllers/admin/sent_emails_controller_test.rb`

**Approach:**
- The observer copies the internal `X-Mailpals-*` header values into columns. They never reach recipients (KTD6).
- One row per recipient address when a message has several.
- The observer rescues and logs its own errors so logging never breaks delivery.
- `refresh_status` calls `Resend::Emails.get(message_id)` and shows `last_event`. It handles a missing key or API error with a flash.

**Test scenarios:**
- Delivering `UserMailer.password_reset` in test creates a `sent_emails` row with mailer `UserMailer`, action `password_reset`, recipient and user ID.
- Delivering `IssueMailer.deliver_issue` records the member's user ID.
- An observer exception does not raise out of `deliver_now`.
- Index filtered by mailer and date range returns matching rows. Stats show counts per mailer.
- `refresh_status` with Resend stubbed to return `delivered` shows it. A stubbed error shows an alert.

**Verification:** Sending any email in dev adds a row visible at `/admin/sent_emails`.

### U8. Marketing opt-out

**Goal:** Users can leave marketing email in one click, and admins can see and set it.

**Requirements:** R18. KTD10.

**Dependencies:** U1.

**Files:**
- Create: migration adding `users.marketing_opted_out_at`
- Modify: `app/models/user.rb` (`generates_token_for :marketing_unsubscribe`, `marketing_opted_out?`, `scope :marketable`)
- Create: `app/controllers/marketing_unsubscribes_controller.rb` (show, create), `app/views/marketing_unsubscribes/show.html.erb`
- Modify: `config/routes.rb` (`get`/`post "unsubscribe/marketing/:token"`, before the existing `unsubscribe/:token` route so it does not shadow)
- Test: `test/controllers/marketing_unsubscribes_controller_test.rb`

**Approach:** Skip `authenticate` and, for `create`, CSRF verification (one-click POST from mail clients). Invalid token shows a friendly error page with 404. Opting out twice is a no-op.

**Test scenarios:**
- GET with a valid token shows the confirm page without sign-in.
- POST with a valid token sets `marketing_opted_out_at`, and `User.marketable` excludes the user.
- POST without an authenticity token succeeds (one-click).
- Invalid token returns 404 with the error page.
- Existing club unsubscribe route `/unsubscribe/:token` still resolves to `members#unsubscribe`.

**Verification:** Unsubscribe link from a test broadcast flips the flag in dev.

### U9. Broadcasts

**Goal:** Compose, preview, test, send and track marketing broadcasts to segments, with exactly-once delivery per recipient.

**Requirements:** R19, R20, R21, R22. KTD7, KTD8, KTD9.

**Dependencies:** U2, U7, U8.

**Files:**
- Create: migrations `broadcasts` (`created_by` with `on_delete: :nullify`), `broadcast_recipients` (unique index on broadcast_id, user_id; `user_id` with `on_delete: :cascade`)
- Create: `app/models/broadcast.rb`, `app/models/broadcast_recipient.rb`, `app/models/broadcast/segment.rb`
- Create: `app/jobs/broadcast_delivery_job.rb`, `app/jobs/broadcast_recipient_job.rb`
- Create: `app/mailers/broadcast_mailer.rb`, `app/views/broadcast_mailer/broadcast.html.erb`, `broadcast.text.erb`
- Create: `app/helpers/broadcasts_helper.rb` (sanitized markdown render)
- Create: `app/controllers/admin/broadcasts_controller.rb` (index, new, create, show, edit, update, destroy draft, `preview`, `test_send`, `deliver`, `resume`), views
- Test: `test/models/broadcast_test.rb`, `test/models/broadcast/segment_test.rb`, `test/jobs/broadcast_delivery_job_test.rb`, `test/jobs/broadcast_recipient_job_test.rb`, `test/mailers/broadcast_mailer_test.rb`, `test/controllers/admin/broadcasts_controller_test.rb`

**Approach:**
- Segment keys: `all`, `active_club_members`, `club_managers`, `recently_active` (with `days` param, default 30), `no_clubs`. Each returns a `User` relation, always chained with `marketable`. `Broadcast#recipient_scope` and `#recipient_count` back the preview count.
- Mailer sets `X-Mailpals-Broadcast-Id` for the observer (U7). It passes `List-Unsubscribe` (marketing URL) and `List-Unsubscribe-Post` through the `headers:` hash of `mail(...)`, the only header path resend-ruby 0.14 forwards (KTD6). The body uses the sanitized helper (KTD9). The footer links to unsubscribe.
- Preview renders the mailer HTML for the current admin into a sandboxed `iframe` via `srcdoc`.
- Test send delivers to the admin with a `[TEST]` subject prefix. It creates no recipient row and writes an audit row.
- Deliver requires the typed word `SEND` plus the shown recipient count. The atomic claim (KTD7) is the only path to `sending`. Edits are refused unless status is draft.
- Recipient job (KTD7, KTD8): row claim, stagger, `limits_concurrency`, `retry_on`, final failure handler marks the row failed. After each row, a finalize check moves the broadcast out of sending when no pending or sending rows remain. Use a conditional update so two finishing jobs do not race.
- Resume is allowed in `sending` or `failed` and follows KTD7.
- Create, update, destroy-draft, `deliver` and `resume` each call `audit!` with segment and recipient count. The `deliver` audit row is written only when the conditional claim succeeds.
- Show page: while status is sending, a Turbo-frame poll refreshes counts every few seconds. Resume shows when status is failed, or when status is sending, `started_at` is older than 10 minutes and no row changed for 10 minutes (this also covers a broadcast with zero rows). The per-recipient list is paginated and filterable by status.

**Technical design:** (directional) finalize = `UPDATE broadcasts SET status = CASE WHEN sent_count > 0 THEN 'sent' ELSE 'failed' END WHERE id = ? AND status = 'sending' AND NOT EXISTS (pending rows, or sending rows updated in the last 10 minutes)`.

**Test scenarios:**
- Segment `club_managers` returns owners and admins and excludes plain members and opted-out users.
- Segment `recently_active` with `days: 7` includes a user with a session 3 days old and excludes one with a session 10 days old.
- Segment `no_clubs` returns users with zero memberships.
- Two concurrent `deliver` requests: only one claims `sending`, and `BroadcastDeliveryJob` is enqueued once.
- `BroadcastDeliveryJob` run twice for the same broadcast creates one recipient row per user.
- `BroadcastRecipientJob` on a row already `sent` sends nothing.
- Two `BroadcastRecipientJob` runs for the same pending row send one email.
- Resume while recipient jobs are still queued sends no duplicates.
- A row left in `sending` for over 10 minutes (simulated crash after delivery) becomes `unknown` on resume, is not resent, and the broadcast finalizes.
- A rate-limit error puts the row back to pending and re-raises for retry. A 5xx error marks the row failed with no retry.
- Resume after new users join the segment does not add them when `recipients_built_at` is set.
- `deliver` writes one audit row. A losing duplicate `deliver` writes none. `resume` writes an audit row.
- Recipient jobs are enqueued with increasing `scheduled_at` spacing.
- Resume on a broadcast claimed as sending but with no recipient rows creates the rows and enqueues them.
- `BroadcastRecipientJob` for a user who opted out after enqueue marks the row `skipped` and sends nothing.
- Successful send marks the row sent, and the final row moves the broadcast to `sent` with correct counts.
- Mailer raises a Resend error on the last attempt: row marked failed with the message.
- Resume after a simulated crash (rows still pending, status sending) enqueues only pending rows.
- `Resend::Mailer#build_resend_params` for a broadcast mail contains `List-Unsubscribe` and `List-Unsubscribe-Post` under `:headers`, and the body contains the unsubscribe URL.
- Body `<script>alert(1)</script>**hi**` renders `<strong>hi</strong>` without the script tag, in preview and in mail.
- Editing a broadcast in `sending` is refused.
- Test send delivers only to the admin and creates no recipient rows.

**Verification:** In dev with letter_opener, a broadcast to a 3-user segment produces 3 emails, 3 `sent_emails` rows linked to the broadcast, and status `sent`.

### U10. Question bank admin and lock-down

**Goal:** Admin CRUD for bank questions, and close the open club-nested routes.

**Requirements:** R23. KTD4.

**Dependencies:** U2, U3.

**Files:**
- Create: `app/controllers/admin/questions_controller.rb`, views
- Modify: `app/controllers/questions_controller.rb` and `config/routes.rb` (remove the club-nested question write routes and actions; index and show redirect to `/admin/questions`)
- Test: `test/controllers/admin/questions_controller_test.rb`, `test/controllers/questions_controller_test.rb`

**Approach:** `/admin/questions` is the only write path, so every bank change is audited (R4). Index filters by category (distinct categories from the table) and searches the prompt. Question delete uses a simple confirm. `random_question` (a club route on `ClubsController`) is untouched. Check every view link to `questions_path` before locking, and leave links for non-admins hidden or removed.

**Test scenarios:**
- Admin creates a question with prompt and category: saved and audited.
- Create without category fails validation and shows errors.
- Category filter returns only that category.
- No writable club-nested question route exists. GET `/clubs/:id/questions` redirects to `/admin/questions`, which redirects non-admins away.
- `GET /clubs/:id/random_question` still works for a club member.

**Verification:** Non-admins cannot change the bank. Admins manage it from `/admin/questions`.

### U11. Retire FeatureUpdateService

**Goal:** One marketing path.

**Requirements:** R25.

**Dependencies:** U9.

**Files:**
- Delete: `app/services/feature_update_service.rb`, `lib/tasks/feature_update.rake`, `UserMailer#platform_updates` and `app/views/user_mailer/platform_updates.*`, and any preview referencing it under `test/mailers/previews/`

**Approach:** Grep for every reference before deleting. `UpdatesController` and `public/updates/` stay.

**Test expectation:** none -- pure removal. Covered by the suite and Zeitwerk eager load in CI.

**Verification:** `grep -r FeatureUpdateService\|platform_updates` returns nothing. `bin/rails zeitwerk:check` passes.

---

## Verification Contract

| Gate | Command | Applies |
|---|---|---|
| Unit and integration tests | `bin/rails db:test:prepare test` | Every unit |
| Touched tests during work | `bin/rails test <files>` | Per unit |
| Lint | `bin/rubocop` | Every unit |
| Security scan | `bin/brakeman --no-pager` | Every unit. New warnings need a fix or a reviewed `config/brakeman.ignore` entry with a note |
| Importmap audit | `bin/importmap audit` | Unchanged pins expected |
| Eager load | `bin/rails zeitwerk:check` | After U11 |
| Browser check | Dev server: sign in as an admin, visit each nav item, run one broadcast to a small segment, impersonate and exit | Before PR |

System tests (`test:system`) are not required for this work. Integration tests cover the controllers.

---

## Definition of Done

- All Rs implemented, with the test scenarios above passing.
- CI's four jobs (brakeman, importmap audit, rubocop, tests) pass.
- No hardcoded admin email remains: `grep -r "yosefserkez@gmail.com" app config` returns nothing.
- `ADMIN_EMAILS` flows from `vars.ADMIN_EMAILS` in `.github/workflows/deploy.yml` through `config/deploy.yml`.
- The PR body tells the owner to:
  1. Create the GitHub repository variable `ADMIN_EMAILS=yosefserkez@gmail.com`.
  2. Add the same line to the local `.env`.
  3. Click the confirmation email after the first deploy.
- No abandoned-attempt code, debug output or unused files remain in the diff.

---

## Risks & Dependencies

| Risk | Mitigation |
|---|---|
| `ADMIN_EMAILS` var not created in GitHub before merge: deploy ships with no admins and `/jobs` locks | Fail-closed is the intended state. The PR body lists the variable as a merge gate. |
| Owner locked out until email confirmation | Confirmation page under `/admin` sends the link in one click. |
| Resend rate limit on large broadcasts | Concurrency limit plus `retry_on` (KTD8), resume (R22). |
| Test DB lacks Solid Queue tables, breaking delivery and delete tests | Load the queue schema into test or stub job lookups (Assumptions). |
| Migrations on production SQLite | Additive only: new tables and nullable columns. |

## Open Questions

- Merge gate: the owner creates the GitHub repository variable `ADMIN_EMAILS` before merge. Without it, the deploy runs with no admins.
- Decision (deferred, default kept): the "signed in within N days" segment uses `sessions.created_at`, but sessions are permanent cookies, so daily users who signed in long ago drop out. The alternative counts a session, answer or comment within N days, which changes R20's wording from sign-in to activity. Implement as written unless the owner picks the activity definition.
