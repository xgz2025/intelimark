# Laterwise TikTok promo (Remotion)

A 20-second vertical promo for TikTok: 1080 × 1920, 30 fps, 600 frames, in
English, Japanese and Simplified Chinese. It's built with [Remotion](https://www.remotion.dev)
and has its own Node dependencies, apart from the app (nothing here touches the
Xcode project or `NextmarkKit`).

| Composition | Language | Output |
|---|---|---|
| `Laterwise-TikTok-EN` | English | `out/Laterwise_TikTok_en.mp4` |
| `Laterwise-TikTok-JA` | Japanese (あとで使う) | `out/Laterwise_TikTok_ja.mp4` |
| `Laterwise-TikTok-ZH` | Simplified Chinese (留一手) | `out/Laterwise_TikTok_zh.mp4` |

## The four scenes

| Frames | Scene | What happens |
|---|---|---|
| 0–90 (0–3 s) | **Hook** | Kinetic type on near-black: "You *save* everything." slams in from the first frame while saves rain into a pile; "Then forget it all." blurs away with them; a coral flood carries over. |
| 90–240 (3–8 s) | **Product reveal** | Cream opens out of the coral; the icon lands with a shine, the name rises letter by letter with its promise; the brand moves up and an iPhone swings in on the Later list, with the reasons a save carries (Read, Buy, Go) popping out. |
| 240–480 (8–16 s) | **Key features** | Three 80-frame beats on real screen recordings, each whipping in with a caption, a lens magnifying the UI detail, and a notification or sticker: a trip reminder before the flight, prices compared with the cheapest first, highlights on the page. |
| 480–600 (16–20 s) | **Call to action** | Coral gradient with drifting ribbons: icon, name, "From saved to done.", the App Store badge (tapped once), the platforms, where to search, and the website. |

The Chinese cut shows no shop's page or product anywhere, as `Docs/promo_posting_guide.md`
asks for Douyin and RedNote: its second feature is the "why you saved it" sheet
with its reading reminder instead of price comparison, its reveal shows the
welcome screen instead of the Later list, and it has no URL (Chinese platforms
limit posts that link out; the end says where to search on the App Store instead).

## Feature cuts (12 s each)

Three shorter videos, each making one promise, in the same three languages:
1080 × 1920, 30 fps, 360 frames. Each opens on a full-screen hook (on screen from
the first frame), shows the feature in the main video's phone-and-lens style, and
ends on a question for the comments beside the app's name.

| Compositions | Feature | Output |
|---|---|---|
| `Laterwise-Shots-EN/JA/ZH` | Screenshot Rescue: the camera roll races past a counter; every screenshot is read, sorted into receipts, tickets, recipes and quotes, and the rest cleared from Photos | `out/cuts/Laterwise_shots_<lang>.mp4` |
| `Laterwise-Book-EN/JA/ZH` | Book pages: the scanner on a book, then one searchable PDF, titled by its page numbers, in the book's own group | `out/cuts/Laterwise_book_<lang>.mp4` |
| `Laterwise-Group-EN/JA/ZH` | Grouping: the same product saved from several shops lands in one group, cheapest first | `out/cuts/Laterwise_group_<lang>.mp4` |

The footage these cuts have, and don't have:

- **Screenshot Rescue has no screen recording.** Only its intro sheet was captured,
  in Chinese. So the Chinese cut shows that sheet, and all three show the reading and
  sorting as an animation of real screenshots (the camera-roll tiles), labelled with
  the app's own four kinds. Record the feature to replace it.
- **Book pages has no Japanese recording.** The Japanese cut plays the English one
  under Japanese captions.
- **Grouping shows shops' pages and products in every language**, so the Chinese
  grouping cut is for TikTok only, not Douyin or RedNote (`Docs/promo_posting_guide.md`).
  The Chinese screenshot and book cuts show no shop's page or product, so they suit
  Douyin and RedNote.

The words are in `src/cuts/copy.ts`; the cuts in `src/cuts/`.

## Safe zones

Everything that must be read stays inside 80–918 px across and 150–1536 px down:
15 % clear on the right (TikTok's buttons) and 20 % at the bottom (caption and
sound), plus the tabs at the top and the left edge. `src/theme.ts` holds the
numbers. To see them, set `showSafeZones` to `true` in the Studio's props panel,
or:

```bash
npx remotion still Laterwise-TikTok-EN out/check.png --frame=300 --props='{"lang":"en","showSafeZones":true}'
```

## Brand

Colours come from the app icon (`Design/AppIcon/README.md`): the coral gradient
`#FF9B62 → #FA6B61 → #E8386A`, warm cream backgrounds and near-black ink, with
the existing promo kit's marker coral `#E8553F` behind keywords. Type is Inter
(as the kit's Inter Display) with Noto Sans JP and SC, loaded from Google Fonts
by `@remotion/google-fonts`; the Japanese and Chinese families load only for
their own composition.

## Commands

Requires Node 20.19+ (or 22.13+).

```bash
npm install
```

```bash
npm run dev        # Remotion Studio: preview and edit
```

```bash
npm run lint       # ESLint and the TypeScript check
```

```bash
npm run build      # bundle (the check that the project builds)
```

```bash
npm run render     # the three 20-second MP4s into out/ (or render:en, render:ja, render:zh)
```

```bash
npm run render:cuts   # the nine feature cuts into out/cuts/
```

Remotion downloads its own headless Chrome on the first render. Where it can't
(no network to remotion.media), pass an installed Chrome or Chromium with
`--browser-executable=<path> --chrome-mode=chrome-for-testing`.

## Footage

`public/` holds trimmed, silent clips of the screen recordings and JPEGs of the
screenshots, cut from the screenshots repository
([xgz2025/Laterwise_screenshots](https://github.com/xgz2025/Laterwise_screenshots))
by `scripts/prepare-assets.sh` (needs ffmpeg). They're committed (about 19 MB), so
the project renders without that repository. To change a clip, edit its times in
the script and run:

```bash
SCREENSHOTS_DIR=~/laterwise_screenshots npm run assets
```

The App Store badge (`public/badge.png`) is Apple's English artwork, as the
existing promo videos use in every language (`scripts/promo/badges` on the
`promo-videos` branch).

## Where things are

- `src/Root.tsx`: the three language compositions, plus each scene on its own
  timeline under "Scenes" for editing.
- `src/LaterwisePromo.tsx`: the four `<Sequence>`s on the 600-frame timeline.
- `src/scenes/`: `Hook`, `Reveal`, `Features`, `CallToAction`.
- `src/copy.ts`: every word and clip per language. Kinetic-text markup: `\n`
  breaks a line, `|` splits Chinese and Japanese into chunks, `*stars*` put words
  on the coral marker, `_` keeps a phrase together.
- `src/components/`: the kinetic text, the CSS iPhone, the lens, the
  notification banner, backdrops and icons.
- `src/cuts/`: the feature cuts (`ShotsCut`, `FootageCut` for book pages and
  grouping), their words, and the pieces they share (the full-screen hook, the
  camera roll, the ending).

Remotion is free for individuals and companies of up to three people; larger
teams need a [company licence](https://www.remotion.dev/docs/license).
