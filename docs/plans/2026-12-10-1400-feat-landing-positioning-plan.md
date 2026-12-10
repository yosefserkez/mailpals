# Landing positioning and signup friction

## Problem

The hero says "Private group newsletters for friends, families & teams". That is a category, not a reason to sign up. "Teams" pulls toward a work tool, which MailPals is not. The page has no meta description and no preview card, so a shared link shows a bare "MailPals". Members read a newsletter every few weeks, but the email never tells them they can start their own club.

## Target

Friends and family who live apart. Siblings in three cities, college friends with kids now, grandparents who want photos. They already have a group chat. The chat is noisy, and nobody tells real stories there.

This is the strongest wedge for three reasons:

- The page already shows it. The mock club, "The Sunday Table", has Nana, a toddler and a sibling abroad.
- The pain is personal and known: "we never really talk anymore".
- Each club has one organizer who invites 5 to 15 people, and each member has other groups. That is the viral loop.

Teams, masterminds and communities stay in "Who it's for", but not in the hero.

## Promise

**A group newsletter for the people you miss.** Every few weeks, your club answers a few good questions. Then everyone gets one email with all the answers. MailPals does the work, and it is free.

## Objections and answers

| Objection | Answer on the page |
|-----------|--------------------|
| "We have a group chat." | The chat is for logistics. The newsletter is for stories you would never type into a chat. |
| "My family won't install anything." | All email. Nobody needs an app. |
| "Sounds like work for me." | MailPals picks the questions, sends the reminders and builds the email. |
| "Nobody will answer." | Gentle reminders, and even a short answer counts. Quiet clubs take a nap and do not spam. |
| "Is it private?" | Only members see the answers. |

## Growth levers, ranked

1. **Viral loop in the newsletter (this PR).** Every member who reads an issue has seen the product work. Add a "Start your own club" line to the newsletter footer. It links to `https://mailpals.net/clubs/new`, so members who are signed in go straight to the form.
2. **Hero copy and CTA (this PR).** New headline and subhead from the promise above. The main button says "Start your club". "Sign in" becomes a small text link, so it does not compete with the main button.
3. **Meta and preview card (this PR).** A real `<title>`, a meta description and Open Graph and Twitter tags in the layout. Invite links (`/join/...`) get the same card, so a link in a group chat looks real.
4. **Return to the right page after email verification (this PR).** Today the verify link always goes to the landing page. A new person who signed up from an invite link loses the club they wanted to join. After this PR, the link goes back to that page, or to "New club" for someone with no club yet.
5. **One-click invite acceptance (follow-up).** An invited member must set a password before they can accept. That is the biggest drop in the funnel. Accept with a signed token (`generates_token_for`, bound to the member's state), and ask for a password later.
6. **Sign up from an invite link (follow-up).** A visitor who opens `/join/:code` with no account lands on "Sign in". Show the join page with a "Sign up to join" button.
7. **Shorter signup form (follow-up).** Drop the password confirmation field. Detect the time zone in the browser and hide the select.
8. **Social proof (follow-up).** Another branch adds live club stats near the hero. After that, add one or two real quotes from club owners, with their consent.
9. **Measure the loop (follow-up).** Count clubs whose owner first joined MailPals as an invited member. That number tells us if lever 1 works.
10. **Style the verify-email page (follow-up).** It is unstyled today, and every new person sees it.

## Out of scope

Stats and a footer on the landing page (other branches). New pages, pricing, analytics tools and A/B tests.
