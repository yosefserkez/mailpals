# Answers: players and short labels for links

## Why

Members share music and video in answers ("Check It Out"), and each one shows as a long
URL with tracking parameters. The issue page and the email are hard to read.

## What

- Every link in an answer or a reply shows a short label (`LinkEmbed.label`), never the
  whole URL: "Listen on Spotify", "Watch on YouTube", "Sinnerman · Apple Music" (from the
  URL's slug), or the site and the start of the path ("nytimes.com/2026/12/13/…").
- On the issue page, a Spotify, YouTube, Apple Music or Apple Podcasts link alone on its
  line becomes the provider's player (`TextFormattingHelper#link_embed_web`). Spotify
  tracks and Apple songs get the short player. A labelled link sits under each player for
  when it can't load. Players load lazily, and YouTube uses youtube-nocookie.com.
- In the email a YouTube link alone on its line shows its thumbnail, which has a fixed
  address. Email can't run players, so the rest are labelled links.
- Nothing is fetched from other sites: the labels and players come from the URL.

## Next

Fetch titles and cover art (oEmbed, Open Graph) in a job when an answer is saved, so the
email can show "Sinnerman · Nina Simone" with its artwork for every provider. That needs a
table, a safe fetcher (no private addresses, a timeout, a size cap) and a refresh rule.
