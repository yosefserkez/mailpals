# Search and AI discovery: let people who look for a group newsletter find MailPals

## Why

Searches for "MailPals" and "private group newsletter" don't show mailpals.net. There was no
sitemap, no canonical URL and one public page. Nothing told search engines to keep invite
links and email token links out of their results either.

## What

1. **Noindex by default.** A default header covers every response. `SearchIndexable` lifts it
   for the front page and the guides. `robots.txt` blocks nothing, because a blocked crawler
   can't see the header.
2. **`/sitemap.xml`** with only those pages, a canonical URL on each, and a 1200×630 share
   picture (`script/share_image.js`).
3. **Structured data** that repeats what the page shows. No ratings, no reviews, no counts.
4. **Three guides** for real searches: Letterloop alternatives, questions for a family
   newsletter, and how to start a group newsletter. Facts about other products link to
   their own pages and carry the date we checked them.
5. **`/llms.txt`**, a short summary for AI assistants.
6. **The front page said nobody needs an account.** People you invite set a password once, to
   accept. The copy now says so.

## Later

Submit the sitemap in Google Search Console and Bing Webmaster Tools. Check in a month which
searches show the guides before writing more of them.
