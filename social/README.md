# Link preview

The deployed game uses a 1200 × 630 PNG card and static Open Graph / Twitter metadata.
`metadata.json` is the source for the title, description, canonical URL, and image alt text.
`preview.png` is the published card. The editable layout in `card.html` uses the game's
depot artwork and arcade font.

After exporting the game locally, run:

```sh
python3 tools/prepare_social.py build/web
```

The deployment pipeline runs this automatically before uploading the site. It validates
the image dimensions and tags and copies the image beside `index.html`, where link
crawlers can fetch it without loading JavaScript or the game.

To refresh the artwork, edit `card.html` and capture it at 1200 × 630 in a browser
at 1× pixel density as `preview.png`. Keep text legible at thumbnail size.
The image URL includes a hash of the artwork. The original `preview.png` URL also
serves the current card. If a chat app has cached the page itself, try sharing the
game URL with a new query string such as `?preview=route99`.
