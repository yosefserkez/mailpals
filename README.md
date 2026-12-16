<p align="center">
  <img src="app/assets/images/mailpals_logo_rect.png" alt="MailPals" width="220">
</p>

<p align="center"><strong>A letter your people write together.</strong><br>
Private group newsletters for friends, families and teams.</p>

<p align="center"><a href="https://mailpals.net">mailpals.net</a> · <a href="https://mailpals.net/guides">Guides</a> · <a href="#getting-started">Run it yourself</a></p>

MailPals is a free, open source web app for private group email newsletters. Your friends or family answer a few questions, and everyone gets one email with all the answers. Use it at [mailpals.net](https://mailpals.net), or run your own copy: it's a Rails app with SQLite, under the MIT license. Looking at other tools? See [how it compares with Letterloop, TogetherLetters and Letter Club](https://mailpals.net/guides/letterloop-alternatives).

![MailPals on a phone: the front page, home with the next question to answer, and an issue](docs/screenshots/overview-light.png)

Every week or two, MailPals asks your people a few good questions. Everyone answers when they have a minute. On the day, one email lands in every inbox with all the answers.

It's simple, low-tech and a little nostalgic on purpose. **Email is the product.** There's no feed, no followers, no likes and no dashboard to check. Members can also add MailPals to their phone's home screen for nudges and one-tap answers, but nobody has to.

## How it works

1. **Start a club.** Name it, invite your people by email or with a link, and pick how often it goes out (every week, every two weeks, every month, or less), on which day and at what time.
2. **Pick a few questions.** MailPals suggests questions for each issue, from "what made you laugh this week?" to "what would you title your memoir?". Keep them, swap them or write your own. Turn on extra sections like Photo Wall, One Good Thing, Shout-outs, Phone a Friend and Check It Out.
3. **Everyone writes back.** Each member gets an email with a link and writes a few lines, maybe with a photo. Drafts save as you type, on any device. Members who haven't answered get a gentle reminder, or one Sunday note that covers all their clubs.
4. **One letter lands.** On the day, every member gets the same newsletter with everyone's answers. They can read it in the email, or tap "Read it on MailPals" to see it on the web, reply to an answer and flip through past issues.

## A tour

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/screenshots/home.png" alt="Home: the next question to answer, the latest issues and your clubs">
    </td>
    <td width="50%" valign="top">
      <h3>Home</h3>
      <p>Home answers "what do I do now?" and "what just landed?".</p>
      <ul>
        <li><strong>Up next</strong> is one card with the next question you haven't answered, across all your clubs. Save and next brings up the following one.</li>
        <li><strong>Just out</strong> is a shelf of the latest issues, each with a quoted answer, a few photos and a link to read it.</li>
        <li><strong>Your clubs</strong> lists every club, the ones going out soonest first.</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>The issue</h3>
      <p>Each issue reads like a page from a magazine: the club's name, the issue number and date, and "Made by" with the people who wrote in shown in bold.</p>
      <ul>
        <li>Questions are headings and answers are the reading text, in a serif.</li>
        <li>Photos sit in a sideways row and open in a viewer with swipe and zoom. Each photo can have a caption.</li>
        <li>Replies fold under each answer ("2 replies"). They show who said what, never when.</li>
        <li>Arrows turn to the older or newer issue.</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <img src="docs/screenshots/issue.png" alt="An issue: the masthead, questions and answers, and a Photo Wall">
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/screenshots/answer.png" alt="The answer form">
    </td>
    <td width="50%" valign="top">
      <h3>Answering</h3>
      <p>The answer form opens from the email link. The same field sits on home in Up next, which is where nudges land.</p>
      <ul>
        <li>Drafts save to the server as you type, so a draft started on a phone is there on a laptop.</li>
        <li>Photos shrink in the browser and upload as soon as you pick them, up to five per issue. Press and hold to reorder them.</li>
        <li>Only saved answers go out. Once an issue is sent, its answers are final.</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>The club</h3>
      <p>A club's page is its scrapbook.</p>
      <ul>
        <li>The current issue comes first, then the latest issues and the next one.</li>
        <li><strong>Club records</strong> are small, friendly stats like most answers, most photos and who's on a roll. Owners can turn them off.</li>
        <li>Past issues show as small covers, each a collage of that issue's photos.</li>
        <li>The tabs (Issues, Photos, Answers, Members) stay pinned as you scroll.</li>
        <li>Admin tools fold into one quiet line at the bottom, so admins read like everyone else.</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <img src="docs/screenshots/club.png" alt="A club page with its tabs, records and past issues, and the Photos tab">
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/screenshots/email.png" alt="The newsletter email">
    </td>
    <td width="50%" valign="top">
      <h3>The newsletter</h3>
      <p>Every newsletter is built to be easy to spot when several land at once.</p>
      <ul>
        <li><strong>Sender:</strong> the club, as "The Sunday Table via MailPals".</li>
        <li><strong>Subject:</strong> the club, issue number and first question.</li>
        <li><strong>Preview line:</strong> who wrote in.</li>
        <li><strong>Read it on MailPals:</strong> a big button above the first answer.</li>
      </ul>
      <p>The newsletter keeps every answer, and its HTML stays well under Gmail's 102 KB clipping limit. Every member email uses the same masthead, button and footer, and has a one-tap unsubscribe link.</p>
    </td>
  </tr>
</table>

It looks the same in light and dark, and follows the device's setting:

![MailPals in dark mode](docs/screenshots/overview-dark.png)

## The app

MailPals is also a Progressive Web App: the website, installed on the home screen, with no app store. It adds convenience but never gates anything. A member who never installs it misses nothing.

- **Nudges:** Web Push, paced by a planner. A member gets at most one nudge at a time, for one question, at an hour when they usually answer. "Not this one" stops the nudges for that question.
- **Badge:** the home screen icon counts the issues waiting for your answer.
- **Share target:** on Android and desktop Chrome, you can share photos or text straight into an answer.
- **Works everywhere:** every feature works in the email, in any browser and in the installed app, on iOS and Android.

To install, open mailpals.net, then:
- **iPhone (Safari):** tap Share, then Add to Home Screen.
- **Android (Chrome):** tap the ⋮ menu, then Add to Home screen or Install app.

## The design system

Everything members see, on the web and in email, follows [DESIGN.md](DESIGN.md):

- **Colour:** paper-and-ink colour tokens for light and dark, with checked contrast.
- **Type:** a serif for what people wrote and a sans for the interface.
- **Doodles instead of emoji:** hand-drawn pictures in `app/assets/doodles`, with PNG copies for email and push.
- **Shared parts:** partials in `app/views/shared/components`.
- **Links you can see without hover:** phones have none.
- **Email rules:** see DESIGN.md.

Copy follows [COPY.md](COPY.md): warm, plain and short.

## Tech

| | |
|---|---|
| Framework | Rails 8.1 on Ruby 4.0.10 |
| Database | SQLite (plus Solid Queue, Solid Cache and Solid Cable) |
| Front end | Hotwire (Turbo, Stimulus, importmap), Tailwind CSS v3 |
| Email | Action Mailer through Resend, then Mailjet, then Brevo when the one before refuses (`MailProviders`), CSS inlined by premailer |
| Push | Web Push (VAPID), Declarative Web Push payloads |
| Authorization | action_policy |
| Deploy | Kamal 2 on one Hetzner server |

There are two Tailwind builds: one for the site (`config/tailwind.config.js`) and one for email (`config/tailwind.mailer.config.js`). Stay on Tailwind v3, because v4's output breaks email inlining.

## Getting started

You need Ruby 4.0.10 (see `.ruby-version`). With [mise](https://mise.jdx.dev): `mise install`.

```sh
git clone https://github.com/yosefserkez/mailpals.git
cd mailpals
bin/setup   # installs gems, prepares the database, seeds sample questions and starts the server
bin/dev     # later: the server, both Tailwind watchers and the job worker (Procfile.dev)
```

Then open http://localhost:3000. Email previews are at http://localhost:3000/rails/mailers.

If your shell's Ruby isn't 4.0.10, Bundler fails with `GemNotFound`. Prefix commands with `mise exec ruby@4.0.10 --`.

### Tests and checks

| Task | Command |
|---|---|
| Unit and integration tests | `bin/rails test` |
| Everything CI runs | `bin/rails db:test:prepare test test:system` |
| Lint | `bin/rubocop` |
| Security | `bin/brakeman --no-pager`, `bin/bundler-audit`, `bin/importmap audit` |
| All of the above | `bin/ci` |

## Where things live

| Path | What |
|---|---|
| `app/models` | The domain. `Club`, `Member`, `Issue`, `IssueQuestion`, `Answer`, `Comment`. Also the helpers that read across them: `Scrapbook` (a club's past), `UpNext`, `JustOut`, `WeeklyNote` and `NudgePlanner`. |
| `app/jobs` | `IssueDeliveryJob`, `IssueReminderJob`, `WeeklyNoteJob`, `NudgePlannerJob`, `PushDeliveryJob` |
| `app/mailers`, `app/views/*_mailer` | Every email, with previews in `test/mailers/previews` |
| `app/views/pwa`, `public/offline.html` | The app's manifest, service worker and offline page |
| `docs/plans` | One plan per product change, written before the code |
| `AGENTS.md` | The product rules and conventions, for people and coding agents alike |

## Deploy

A push to `main` runs CI, then deploys to production with Kamal (`.github/workflows/deploy.yml`). The container runs `bin/rails db:prepare` on boot, so migrations run on deploy. Merge only what's ready to ship.

To run your own copy, fork the repo, point `config/deploy.yml` at your server, and set these secrets:

- `RAILS_MASTER_KEY`
- `KAMAL_REGISTRY_PASSWORD`
- `RESEND_API_KEY` and `RESEND_WEBHOOK_SECRET`
- `MAILJET_API_KEY`, `MAILJET_SECRET_KEY` and `BREVO_API_KEY` (the fallback mail providers) `MAIL_PROVIDERS` (the order to try them, default `resend`), and `MAIL_WEBHOOK_TOKEN` (the secret in their webhook URLs; register them with `bin/rails mail:webhooks`)
- `VAPID_PUBLIC_KEY` and `VAPID_PRIVATE_KEY`

Without the VAPID keys, push is off. Never rotate them, because that voids every device's subscription.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md) first.

- Product changes start with a plan in `docs/plans/`.
- Write the failing test first for any change in behavior.
- Every member feature has to work in email, in the browser and in the installed app.
- Before adding a setting, ask whether a good default would remove the need for it.

## Security

To report a vulnerability, see [SECURITY.md](SECURITY.md). Do not open a public issue.

## License

MIT. See [LICENSE.txt](LICENSE.txt).

<sub>The screenshots are of the app running locally with sample data. The people and clubs in them are made up.</sub>
