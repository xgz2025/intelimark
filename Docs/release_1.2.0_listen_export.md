# 1.2 plan: Listen and Export with highlights

Two Pro features for reading, planned Dec 10 after the 1.1.0 paywall review (§5 there: the
Reader, its Appearance settings and offline reading stay free; Pro is for what keeps working
for people or saves them time). They join what 1.2 already has: the "Work" release (the
Friday Recap, `prd.md`, `ai_sessions_spec.md`), price protection after purchase (PRD M10) and
the papers' first-page fallbacks deferred from 1.1.0 (A3), and charts a page draws in
reading copies (`release_1.2.0_drawn_figures.md`).

1. **Listen.** Laterwise reads a saved article aloud, on device, and keeps going on the Lock
   Screen, with the screen off and through AirPods. Articles become something to play on a
   commute or a walk.
2. **Export with highlights.** An article, with its highlights and notes, as Markdown, PDF or
   to Notes; and every highlight in the library at once, as a folder of Markdown files.

Status: **planned, not started.** Nothing here is built; build after 1.1.0 ships.

## 0. Jobs and progress

Status is one of **Not started**, **In progress**, **Built** (on a branch, CI green, checks by
eye to do) or **Done**.

| ID | Job | Section | Size | Status |
|---|---|---|---|---|
| **L** | **Listen** | | | |
| L1 | Speech script: an article's copy turned into what's read, block by block | §1.2 | M | Not started |
| L2 | Player: voices, speed, paragraph skip, position kept | §1.3 | M | Not started |
| L3 | Lock Screen, Control Center, AirPods, interruptions, background audio | §1.4 | M | Not started |
| L4 | Reader: the sentence read is marked and followed; tap a paragraph to start there | §1.5 | S | Not started |
| L5 | Mini player in the app on iPhone and iPad; Mac toolbar and menu commands | §1.6 | S | Not started |
| L6 | Listen to Later: play the next saved article when one ends | §1.7 | S | Not started |
| L7 | Shortcuts and Siri: Listen to an Item, Resume Listening | §1.8 | XS | Not started |
| **X** | **Export with highlights** | | | |
| X1 | Article as Markdown with highlights, notes and its details | §2.2 | S | Not started |
| X2 | Article as PDF, styled like the Reader, highlights in their colours | §2.3 | M | Not started |
| X3 | Send to Notes and other apps | §2.4 | S | Not started |
| X4 | Export All Highlights: a folder of Markdown files | §2.5 | S | Not started |
| **P** | **Pro and release** | | | |
| P1 | Pro: features, paywall rows, where Pro is offered | §3 | S | Not started |
| P2 | Strings in six languages, What's New, product page captions | §4 | S | Not started |
| P3 | Tests and device checks | §5 | S | Not started |
| **E** | **Launch event** (`in_app_event_1.2.md`) | | | |
| E1 | Listen Week: all of Listen (not exports) for everyone between two dates fixed in the build | §6 there | XS | Not started |
| E2 | Deep link `nextmark://listen` for the event | §6 there | XS | Not started |
| E3 | Event media from a TestFlight build | §5 there | S | Not started |

Roughly eight to ten sessions in all, plus device testing; Listen is about two thirds of it.

## 1. Listen

### 1.1 What people get

A **Listen** button (headphones) in the Reader's toolbar and in the item's Read menu. It
starts where the Reader was left, reads in a natural voice of the article's language, and
keeps going in the background. Playback shows on the Lock Screen and in Control Center with the
article's title, site and picture; AirPods and car controls pause, resume and skip a
paragraph. Everything happens on the device: no text leaves it, it works offline, and it costs
nothing per listen.

Listen needs the article's offline copy (the same one the Reader shows). An item without one
offers **Make Offline Copy** first; a PDF waits for L1's phase 2 (§1.2).

### 1.2 Speech script (L1)

The `ReadingDocument` copy is turned into a list of **spoken blocks**, one utterance each (long
single utterances are where the system speech engine is least reliable):
- the title, then the author and site ("By Ada Lovelace, on dev.to"), then each paragraph;
- headings read with a pause before and after;
- list items read one by one;
- **skipped:** figures (their caption is read, "Figure: …"), code blocks ("Code skipped"),
  tables ("Table skipped: <caption>"), navigation left in the copy, footnote markers and the
  "Something missing?" line;
- formulas read from their one-line text (`MathLine`, 1.1.0 G33), with the symbols the speech
  engine misreads spelled out (², ₁, ∑, √ …); a formula longer than a sentence is read as
  "Formula skipped";
- links read as their words, never their addresses; URLs in the text shortened to the site.

Each block keeps its range in the copy, so the Reader can mark it (L4) and the place can be
saved (L2). The script is pure Swift on the copy and fully unit-tested.

**Phase 2 (in 1.2 if time allows):** PDFs, from PDFKit's text page by page, with headers, page
numbers and hyphenation at line ends removed. Scanned books, from their recognised text.

### 1.3 Player (L2)

- `AVSpeechSynthesizer`, one shared player for the app (only one article plays at a time).
- **Voice:** the best installed voice for the article's language (Premium, then Enhanced, then
  the default), chosen once per language in **Settings › Reading › Listen** and overridable
  there. When only the default voice is installed, the settings show how to download a better
  one (Settings › Accessibility › Spoken Content › Voices), since the default voices sound
  noticeably robotic. Personal Voice is offered where the person has made one and allows it.
- **Speed:** 0.75× to 2×, in steps; kept per person, not per article.
- **Skip:** previous and next paragraph; a 15-second step isn't meaningful for speech that has
  no fixed timeline.
- **Sleep timer:** 15, 30 or 60 minutes, or the end of the article.
- **Place kept:** the block being read is saved with the Reader's place (`ReaderPlaces`), so
  listening and reading continue from each other, on this device. Progress (percent and
  minutes left) is estimated from the words left and the speed.
- The article is marked read when it's listened to the end, the same as reading to the end.

### 1.4 Background, Lock Screen and interruptions (L3)

- `UIBackgroundModes` gains `audio`; the audio session is `.playback` with the
  `.spokenAudio` mode, so other apps' audio pauses rather than mixes, and podcasts-style
  ducking applies.
- **Now Playing:** title, site, the item's picture (or the site's icon), elapsed and total
  estimate, rate.
- **Remote commands:** play, pause, toggle, next/previous track mapped to paragraphs, change
  rate. Seek is left off: speech has no exact timeline.
- **Interruptions:** a call or Siri pauses; it resumes when the system says it may. Unplugging
  headphones or AirPods coming out pauses, as Apple's apps do.
- The player is stopped and its session deactivated when nothing's playing, so Laterwise
  doesn't hold audio or appear as playing.
- App Review: background audio is used only while speech is actually playing.

### 1.5 In the Reader (L4)

- The sentence being read is shown with a soft underline in the accent colour, distinct from
  highlights; the page follows it unless the person scrolls away, then a **Back to Listening**
  pill returns to it.
- Tapping a paragraph while playing asks "Listen from Here".
- A highlight can be made while listening, as at any time.

### 1.6 Mini player (L5)

- **iPhone and iPad:** while something plays, a bar above the tab bar (iOS 26's tab-view
  bottom accessory) with the title, play/pause and next paragraph; tapping it opens the
  Reader at the place read.
- **Mac:** a Listen button in the Reader window's toolbar; **Play/Pause**, **Next Paragraph** and
  **Previous Paragraph** in a Controls menu, with keyboard shortcuts; Now Playing in Control
  Center as on iPhone.

### 1.7 Listen to Later (L6)

When an article ends, the next unread article in Later with an offline copy starts after a
short "Up next: <title>" (with Skip), until the person stops or the sleep timer ends. Off by
default; a switch in Settings › Reading › Listen and in the player's menu.

### 1.8 Shortcuts and Siri (L7)

App Intents: **Listen to Item** (pick an item) and **Resume Listening**. They also appear in
Spotlight and on the Action button.

### 1.9 Risks

- **Voice quality.** Default voices are the weakest part; the download hint and Personal Voice
  mitigate it. Neural voices from a server would sound better but break "on device, Data Not
  Collected" and cost money per listen: not planned.
- **Speech engine quirks** in the background (stopping after long utterances, delegate
  callbacks after a stop): one paragraph per utterance, a watchdog that resumes the next block
  if no progress arrives, and the player as the one owner of the synthesizer.
- **Mixed languages** in one article are read in the article's main language.
- **Battery:** speech synthesis is cheap; the screen being off is the main saving.

## 2. Export with highlights

### 2.1 What people get

**Export…** in the item's More menu and in the Reader's Share menu, for articles, PDFs and
book scans, with three choices:
- **Markdown** for Obsidian, Bear, Logseq and the like;
- **PDF**, a clean, printable copy;
- **Notes**, through the share sheet.

And one option: **Highlights only** or **Whole article with highlights**.

Already free in 1.1.0 and staying free: **Copy Highlights as Markdown** (the highlights
section's Copy) and the book scan's Export Text as PDF and Export as Markdown. A person's own
words and highlights can always be taken out; Pro adds the full article, the formatting and
the whole-library export.

### 2.2 Markdown (X1)

- **Front matter** (YAML, which Obsidian and others read): title, author, site, link, saved
  date, published date, DOI and keywords where known, tags from groups.
- **Whole article:** `ReadingDocument.markdown` (1.1.0) with each highlight wrapped as
  `==text==` (the highlight syntax Obsidian, Bear and iA Writer read), and its note as a
  quote under the paragraph. A setting chooses `==text==` or **bold** for apps without it.
- **Highlights only:** the existing format (§ `HighlightRecord.markdown`), with front matter.
- Formulas as their one-line text; with a MathML source, optionally as LaTeX (`$…$`), the form
  Obsidian renders.
- Pictures linked by their address (no files beside the Markdown in 1.2); a highlight that
  couldn't be placed in the copy is listed at the end under "Not found in this copy".
- File name: the title, cleaned for file systems; `.md`.

### 2.3 PDF (X2)

- Made from the Reader's own page: the same styles (1.1.0 G35), the light theme whatever the
  screen's, highlights in their colours, notes as numbered notes at the end.
- A header with the title, author and link; page numbers at the foot.
- `WKWebView`'s PDF output (it keeps math, tables and code as the Reader shows them), paged
  to A4 or Letter by the device's region.
- Highlights only: a short PDF of the quotes and notes, in the same style.

### 2.4 Notes and other apps (X3)

- Apple Notes has no API for apps; the share sheet is the way in. The share item carries the
  article as rich text (HTML/RTF), so Notes keeps headings, links and highlights (as bold or a
  background colour Notes keeps), plus the link to the page.
- The same item suits Mail, Messages and other apps that take rich text.

### 2.5 Export All Highlights (X4)

**Settings › Data › Export All Highlights…**: a folder with one Markdown file per item that has
highlights (highlights only, with front matter), chosen with the system's folder picker. For
people moving to or from Obsidian or Readwise. Large libraries are written in the background
with progress; nothing is uploaded.

### 2.6 Risks

- **Highlights that can't be placed** in the current copy (the page changed): listed rather
  than dropped.
- **Long articles as PDF** (memory while rendering): paged rendering, tested on a 30,000-word
  article.
- **Markdown dialects** differ; front matter and `==` are the de facto standard, with the bold
  fallback.

## 3. Pro (P1)

Following the 1.1.0 paywall review: charge for the gain, not the basics; offer Pro once at
the moment the value is felt, never on every visit.

| Feature | Free | Pro |
|---|---|---|
| Listen | The first two minutes of any article | Whole articles, background play, Listen to Later, sleep timer |
| Copy Highlights as Markdown | Yes (as in 1.1.0) | Yes |
| Export, highlights only | Markdown | Markdown, PDF, Notes |
| Export, whole article with highlights | No | Markdown, PDF, Notes |
| Export All Highlights | No | Yes |

- New `ProFeature` cases `listen` and `exports`, with paywall rows: "Listen to articles: saved
  articles read aloud, on the Lock Screen and with the screen off" and "Export with
  highlights: articles with your highlights and notes, as Markdown, PDF or to Notes."
- **Where Pro is offered:** when the free two minutes end (playback pauses with "Keep
  listening with Pro", once per article and at most once a week as a sheet); when a Pro
  export format is chosen. No locks on the Listen button itself.
- The 14-day yearly trial covers both, so a trial shows them working.
- The free two minutes are per article on this device, so trying Listen on several articles
  is possible.

## 4. Strings and listing (P2)

About 40 new strings (buttons, settings, player, paywall rows, export options), in all six
languages. What's New and a product page caption: "Listen to any saved article" and "Export
with your highlights". A Listen screenshot (Lock Screen player over the Reader) suits both
the default page and the Read Later product page.

## 5. Tests and checks (P3)

**Unit tests:** speech script (skips, headings, lists, formulas, links, ranges); place saving
and restoring; time-left estimate; Markdown front matter, highlights wrapped across inline
formatting, notes, missing highlights, file names; Export All file naming and duplicates.

**Device checks:**
- Listen with the screen locked for 20 minutes; a phone call in the middle; AirPods out;
  CarPlay controls; Control Center and Lock Screen on iPhone and Mac.
- Chinese, Japanese, German, French and Spanish articles, each with its own voice.
- An arXiv paper: formulas skipped or read sensibly, figures captioned.
- Export a long article as PDF and Markdown; open the Markdown in Obsidian and the PDF in
  Preview; send to Notes from iPhone and Mac.
- Export All Highlights with a few hundred items.
