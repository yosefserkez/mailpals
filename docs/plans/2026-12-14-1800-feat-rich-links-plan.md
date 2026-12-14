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

## Previews (second PR)

- `LinkPreview` keeps one row per URL: title, description, site name, picture URL, and a
  status (pending, ready, failed). Saving an answer whose words changed queues
  `LinkPreviewJob` for each new link (at most 10 per answer).
- `LinkPreview::Fetcher` reads Open Graph and Twitter card tags, then `<title>`. YouTube
  goes through its oEmbed endpoint. Apple's banner art is swapped for the square cover.
- Safe fetching: `ssrf_filter` allows public addresses only, checks each redirect (at most
  4) and pins the connection to the checked address. 5-second timeouts, 512 KB cap, HTML
  or JSON only, https pictures only.
- A good preview is fetched again after 30 days, a failed one after a day, and only when
  the link is saved again. The job never retries.
- Issue page: a link alone on its line with a preview and no player becomes a card. Email:
  every link alone on its line with a preview becomes a card (players included), a table
  with the cover on the left, or a video's thumbnail on top.
- Pictures load from the other site. The web card sends no referrer. Mail clients such as
  Gmail proxy them.
- `bin/rails link_previews:backfill DAYS=30` queues previews for recent answers.
- Replies and the archive keep labels only.

## Compact, not a media player (third PR)

- A player shows in place only when it's small: Spotify's one-line player (80px, every
  kind) and an Apple song or podcast episode (175px). An Apple album or show (450px) is a
  card or a label.
- YouTube and Vimeo are cards with a 16:9 thumbnail and a play mark. A tap swaps the card
  for the player (`link_card_controller.js`), so no player loads with the page. Without
  JavaScript the card links out.
- TikTok links out with its label: its player is a 578px vertical video, and its oEmbed
  gives no title or picture.
- oEmbed first where it gives a title: YouTube, Vimeo, SoundCloud and Bluesky. Spotify
  stays on Open Graph, which names the artist. X and TikTok give nothing and stay skipped.
- Email cards are a few lines tall: an 80px square, or a 128x72 video thumbnail.
