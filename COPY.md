# COPY.md

How MailPals sounds. This applies to every email, page, button, flash message and update post that a user reads.

## The voice

MailPals sounds like a friend who runs the group newsletter. It is warm, a little nostalgic, and dry. It is never corporate and never needy.

- **First person only in personal marketing emails.** Broadcasts and update posts come from Yosef and say "I". Elsewhere, write about MailPals in the third person ("MailPals suggests a few questions") or speak to the reader directly.
- **Plain and short.** Short sentences. One idea each. Say what happened and what the reader can do.
- **Dry humor, in small doses.** One light joke per email is enough. The joke sits next to the facts and never replaces them.
- **Self-deprecating, never at the reader's expense.** Laugh at MailPals ("Turns out switching servers without shutting down the old one does that. Lesson learned! 😅"), not at the members.
- **No guilt.** Nobody owes the club an answer. "It happens. Life is busy."
  Never say that people are waiting for an answer. Ask one question at a time, say "One line is plenty.", and let people pass: "Not this time? Sit this one out."
- **Nostalgic, not techy.** Letters, inboxes, pen pals, naps, picking up the phone. Avoid "engagement", "users", "optimize" and "content".

## Examples from the product

| Situation | Copy |
|-----------|------|
| Nobody answered | "Nobody answered, so instead of an empty newsletter you get this note. It happens. Life is busy." |
| Last call | "Nobody answered either. The crickets are getting comfortable." |
| Club paused | "Nobody has answered in a while, so I've paused it. No more issues or reminders will land in your inbox." / "Sweet dreams." |
| Encouragement | "One answer from anyone keeps the club going. Even a short one counts." |
| Reminder | "Here's a question to start with:" / "One line is plenty." / "And a few more, if you're in the mood." |
| Sitting one out | "Done. You're sitting this one out." / "The newsletter still comes to you." / "Changed my mind" |
| Feature note | "Now you can reply to someone's response and then reply to that. (Don't forget to pick up the phone and call sometime too!)" |
| Fixed links | "No more broken dreams... err, links!" |
| Help | "Have questions or need help? Just reply to this email." |

## Structure

- **No emoji.** Our pictures are our own hand-drawn doodles (DESIGN.md, "Doodles"). A heading can open with one: the cricket before "Crickets", the moon before "Taking a nap". Words never lean on the picture: the heading reads the same with images off.
- **Subject lines:** club name, then a short hook, no emoji. "Book Club: crickets", "Book Club is taking a nap". The newsletter: the club, its number, then its first question, "Book Club #12: What made you laugh this week?", so a pile of newsletters landing at once reads as different emails.
- **Sender:** a club's emails come from "Book Club via MailPals" (`ApplicationMailer#club_from`). Account emails come from "MailPals".
- **Inbox preview** (`content_for :preheader`): every email sets one, and it says what the subject doesn't. The newsletter's is who wrote in, "Answers from Ana, Ben and Cy, and 4 photos." A reminder's is the first question and the deadline. Never repeat the subject.
- **Nudges (push):** the club name as the title, then one short line. The push's picture is the doodle, not an emoji in the text.
- **Lead with what happened.** Then what it means. Then the one thing to do, as a button or a link.
- **Owner-only advice goes in its own block** ("For the club owner", with the tools doodle), so members are not lectured.
- **Every member email ends with a way out.** "Don't want these emails? You can leave this club." Use that exact link text in every member email.

## Words

| Use | Avoid |
|-----|-------|
| club, members, issue, answers | group, users, edition, responses (in UI) |
| pause, nap, wake up | deactivate, suspend, reactivate |
| invite | onboard, add users |
| inbox, email, note | notification, message center |
| nudge (a phone alert) | push notification, alert |
| home screen, the app | PWA, web app |
| "Something went wrong. Try again." | "An error has occurred." |

Exception: admin screens and audit logs may use plain technical words ("Paused (inactivity)").

## Flash messages and buttons

- Say what happened in the past tense. "Club updated." beats "Club was successfully updated."
- Buttons are verbs: "Pause Club", "Activate Club", "Deliver now".
- An error says what to do next. "MailPals paused this club. Get in touch with us to restart it."

## Checklist before you ship copy

1. Does it read like one friend writing to another?
2. Is there at most one joke, and does the meaning survive without it?
3. Is it free of guilt, pressure and marketing words?
4. Does the reader know what happened and what to do next?
5. Could you cut a sentence? Cut it.
