# Question library: public pages of questions, each one a way to start a club

## Why

People search for questions to ask their family, grandparents, friends and teams. We have
hundreds of good ones and only one public page of them.

## What

1. **`/questions`** lists the packs. **`/questions/:slug`** shows one pack, in 4 to 6 headed
   groups, 35 to 50 questions each. Packs: `grandparents`, `long-distance-friends`, `teams`.
   Family has a page already (`/guides/family-newsletter-questions`); the index links to it, so
   two pages don't compete for the same search. It also becomes the `family` pack for item 3.
2. **Every question comes from `db/questions.yml`,** word for word, and a test checks it. If a
   pack needs a question we don't have, add it to that file in the right category
   (`Question.add_new_suggestions` adds new ones in production; it's run by hand).
   Pick by hand. A question must suit that audience: nothing about dating in `teams`.
3. **"Start a club with these."** Signed out, it goes to sign-up, then email verification, then
   the new club form. Signed in, to the new club form. The pack rides along (`?questions=slug`,
   allowlisted) and the form says which questions the club starts with. The new club's first
   issues draw their questions from the pack instead of the whole table (a plain
   `attr_accessor` on Club, no migration).
4. **Search.** `SearchIndexable`, canonical URLs, titles and descriptions that match what people
   type, structured data that says only what the page shows, the sitemap, `public/llms.txt`, and
   links between the packs, the guides and the front page. Follow AGENTS.md, "Search and AI assistants".
5. Each page has a short, useful introduction and a few tips that fit that audience. No filler.

## Not doing

A page per question, search, voting, or questions that members wrote.
