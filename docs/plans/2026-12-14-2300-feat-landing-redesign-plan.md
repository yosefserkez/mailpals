# The front page, redesigned

## Why

The front page still looked like the old site: a big logo, a card of buttons, browser
and email mockups, a grid of section cards, six icon tiles and five FAQs. It told
several stories at once and didn't use the design system the rest of the site now does.
New people should get what MailPals is in one screen, and want to try it.

## The story, top to bottom

1. **What it is.** "A letter your people write together." One paragraph: a few good
   questions every week or two, everyone answers when they have a minute, one email
   lands with all the answers. One button, "Start a club", and "Free. Private. All by email."
2. **What it looks like.** A sample issue on a little stack of paper (like the photo pile
   on covers), built from the issue page's own parts: masthead, dateline, "Made by" with
   the people who wrote in bold, a question, three answers and a Photo Wall. It's markup,
   so it follows light and dark.
3. **How it works.** Three steps, each with its doodle: pick a few questions, everyone
   writes back, one letter lands.
4. **The questions.** "Better than 'How's it going?'": one sample question at a time and
   "Another one" (`shuffle_controller.js`). Without JavaScript, the first shows and the
   button stays hidden.
5. **Who it's for, and what it isn't.** One line of who, then three promises with doodles:
   just email, only your people (no feed, no likes), no pressure.
6. **On your home screen, too.** MailPals is also an app: the website, installed, with
   no app store. Nudges, the badge and answering in a tap. Android and desktop Chrome get
   an "Add to home screen" button (`install_banner_controller.js`), iPhone the Share
   steps, and "How to add it" jumps to the footer. Email still does everything.
7. **Questions about questions.** Five FAQs, the app mentioned as optional.
8. **One way in.** "Start your club in two minutes".
9. **Footer.** The logo, and how to add MailPals to the home screen on iPhone and Android.

Where the page used to say "all by email", it now says "by email, with an app if you
like": we don't call it a native app, and we never make it a requirement.

## Rules kept

- Tokens, the two typefaces, doodles, no emoji (DESIGN.md). Links look like links.
- Visitors get the logo and "Sign in" at the top; signed-in members see the usual header
  and "Go to your clubs" in place of "Start a club".
- A title, a meta description and Open Graph tags, so a shared link reads well.
- The section cards and the "Who it's for" icon grid are gone: fewer things, said once.
