# Laterwise YouTube how-to guides

Five guide videos and five Shorts, one of each per feature, for the YouTube channel: how to highlight web
pages, save articles and PDFs, compare prices, track prices, and scan book pages.

They're rendered by `scripts/guides/guides.py`. What each one shows and says (cuts,
captions, subtitles, YouTube text) is in `scripts/guides/copy_guides.py`.

## The videos

| Guide | File | Length | Pro |
|---|---|---|---|
| How to highlight web pages | `highlight.mp4` | about 57 s | Colors on the page, more than 3 per page, Copy All |
| How to save articles and PDFs to read later | `articles.mp4` | about 50 s | Free (more than 1 read reminder is Pro) |
| How to compare prices across shops | `compare.mp4` | about 58 s | Price comparison |
| How to track prices and get price-drop alerts | `tracker.mp4` | about 51 s | Auto Price Watch, price history, alerts |
| How to scan book pages into a searchable PDF | `book_scan.mp4` | about 54 s | Saving more than one page per scan |

- **Format.** 1920×1080, 30 fps, H.264 High with AAC stereo audio.
- **Layout.** A title card first. Then each step: the screen recording in an iPhone on the
  left, and the step number, what to do and why on the right, with a progress bar.
  Tips sit between the steps, and a recap card with the App Store line closes the video.
- **Pro.** Pro steps carry a PRO badge. The title card, closing card and description say
  what is Pro.
- **Sound.** A calm music bed and a soft pop on each step. Both are synthesised by the
  script (with `scripts/promo/audio.py`'s instruments), so nothing can draw a copyright claim.
- **No voice-over.** There's no text-to-speech voice available to the script. The
  on-screen steps carry the guide, and the subtitles repeat them.
- **Privacy.**
  - People's names and faces in the share sheet's suggestions row are blurred.
  - The Mac's sidebar, which lists the personal "Liar's poker" group, is cropped out.

## Files per guide

| File | What it is |
|---|---|
| `<name>.mp4` | The video |
| `<name>_thumbnail.png` | 1280×720 custom thumbnail |
| `<name>.en.srt`, `<name>.ja.srt`, `<name>.zh-Hans.srt` | Subtitles in English, Japanese and Simplified Chinese, timed to the steps |
| `<name>_youtube.txt` (and `.json`) | Title, description with chapters, and tags |

## Posting checklist (each video)

1. Upload `<name>.mp4`.
2. Paste the title, description and tags from `<name>_youtube.txt`.
   - The description's chapters are computed from the video, each 10 s or longer, so
     YouTube shows them.
3. Set `<name>_thumbnail.png` as the thumbnail.
4. Subtitles: in **Subtitles › Add language › Upload file › With timing**, add the three `.srt`
   files (English; Japanese; Chinese (Simplified)).
   - YouTube can then auto-translate the title and description too, or you can add
     them per language.
5. Settings:
   - Audience: "No, it's not made for kids".
   - Category: Science & Technology (or Howto & Style).
   - Altered content: No (real screen recordings).
   - Paid promotion: not needed (it's our own app).
6. Add the video to a playlist named **Laterwise how-to guides**.
7. End screen: the closing card lasts 6 s.
   - Put the end-screen elements (next guide, subscribe) over the phone on the left, so
     the recap and the App Store line stay readable.
8. Pin a comment with the App Store link: https://apps.apple.com/app/id6822739724

Suggested order to publish: compare, tracker, highlight, articles, book scan. Price
comparison is what the default product page and the ads lead with.

## Rebuilding

The script needs Python 3 with Pillow and NumPy, ffmpeg, and the Inter font. Rebuild with:

```bash
git clone https://github.com/xgz2025/Laterwise_screenshots ~/laterwise_screenshots
python3 scripts/guides/guides.py                 # all five
python3 scripts/guides/guides.py compare tracker # some
```

- **Where things are.** `SCREENSHOTS_DIR` points at the captures (default
  `~/laterwise_screenshots`). `OUTPUT_DIR` is where results go (default
  `scripts/guides/out`, git-ignored).
- **Changing a step.** Each cut names its recording, its start and end, and its speed. A
  step's last frame is held until its words have had time to be read.
- **New recordings.** Check a new recording for people's names or faces in share sheets,
  the "Liar's poker" group and newspaper headlines. Blur or cut them (`blur=`, `crop=`).

## Later

- **Japanese versions.** There are Japanese recordings for highlights, articles, price
  comparison and the price tracker (`iPhone/Japannese/`), but none for book scanning.
  Japanese videos need the CJK font (`fonts-noto-cjk`) and Japanese step text in place of
  the English.

## Shorts

`scripts/guides/shorts.py` makes a 9:16 Short of each guide: 1080×1920, 30 fps, about 21–24 s.
They're written to `OUTPUT_DIR/shorts/`.

| Short | Hook | Pro |
|---|---|---|
| `compare_short.mp4` | Same watch. 5 shops. Which one is cheapest? | Price comparison |
| `tracker_short.mp4` | Your wishlist, price-checked every day. | Auto Price Watch, alerts |
| `highlight_short.mp4` | Highlight any web page. Find it right where it was. | Colors, more than 3 per page |
| `articles_short.mp4` | Too many tabs? Save it. Read it later. | More than 1 reminder |
| `book_scan_short.mp4` | Scan a book. Search every word. | Multi-page scans |

- **Shape.** Each opens with the hook over the payoff. Then come five numbered steps over
  quicker cuts of the same recordings, and a closing card: "Search “Laterwise” on the App
  Store", with the feature's Free/Pro line.
- **Safe zones.** The words sit above the phone, clear of the Shorts overlay at the bottom
  and the buttons on the right.
- **Sound.** The promo films' upbeat track (`scripts/promo/audio.py`), with a whoosh on each
  cut and a pop on each step. It's mastered to −14 LUFS, and nothing in it can draw a
  copyright claim.
- **Per Short.** There's also a 1080×1920 cover (`<name>_short_cover.png`) and its title,
  description and tags (`<name>_short_youtube.txt`). Each title ends in #Shorts.
- **Other platforms.** The same files work on TikTok and Instagram Reels. Follow
  `Docs/promo_posting_guide.md` there (founder framing, "Your brand" disclosure on TikTok).
- **Linking.** On YouTube, link each Short to its full guide with the "Related video"
  field, so viewers can go from the Short to the walkthrough.

Rebuild with `python3 scripts/guides/shorts.py [name ...]`. The step lines and cuts are in
`SHORTS` in `scripts/guides/copy_guides.py`.
