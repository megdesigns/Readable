# Readable web reader (archived 2026-11-30)

The browser version of Readable — the passage feed, the speed reader, the Apple Music
player and the bundled books. It ran at `readable.mariangasinu.com` until the iPhone app
became the product; the landing page took over the root of the site on 2026-11-30.

Kept here for reference, not served. Nothing links to it any more.

- `index.html` — the feed reader (what used to be the homepage)
- `speed-reader.html` — word-at-a-time reader
- `styles.css`, `reader.js`, `brand-mark.svg`, `read.svg`, `readable-logo.svg`
- `books/` — the bundled .txt books (untracked: `books/` is in .gitignore)

To run it again, serve this folder: the pages reference each other relatively. The icon and
manifest links still point at the site root, so those three tags would need fixing first.
