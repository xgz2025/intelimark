# Release 1.1.0 plan

1.1.0 follows 1.0.2. It's a quality release built around two improvements people will notice:

1. **PDF articles.** Every PDF saved should show its own title, authors and summary, and its
   keywords should be searchable.
2. **Book scans.** The scanned text should be accurate, searchable in every language, and
   exportable as a real, readable text PDF.

The rest comes from the 1.0 handoff's next jobs: an in-app review prompt at good
moments, a Redeem Code button, the redesigned Screenshots search, Compare polish, and
the Japanese price chart's truncated dates.

Status: **proposed**. The decisions still open are listed in §8.

## 1. Scope at a glance

| # | Item | Kind | Free / Pro | Size |
|---|---|---|---|---|
| 1 | PDF metadata: subject, keywords, XMP, first-page fallbacks | Enhancement | Free | M |
| 2 | Paper platforms: more PDF links mapped to their article pages, DOI lookup | Enhancement | Free | M |
| 3 | Search: authors, keywords, venue and DOI searchable; Chinese and Japanese words found mid-sentence | Bug fix + enhancement | Free | M |
| 4 | Book scan text accuracy (reading order, all pages kept, hyphens, line placement) | Bug fixes | Free | M |
| 5 | Book scan: export the text as a reading PDF | Enhancement | See §8 | M |
| 6 | Screenshots search redesign (Photos-style) | Enhancement | Free | M |
| 7 | Review prompt at more good moments | Enhancement | — | S |
| 8 | Redeem Code (paywall and Settings) | Enhancement | — | S |
| 9 | Compare view polish | Polish | Pro (as today) | S–M |
| 10 | Price chart dates as short dates (Japanese "11/9", not 「11月9…」) | Bug fix | Pro (as today) | XS |

S is up to 2 days, M is 3–5 days, XS is under half a day.

**Not in 1.1.0.** The PRD and the strategy doc call the AI-sessions "Work" release (S2–S7,
the Friday Recap R1, R3) "1.1". This plan moves it to **1.2**, so 1.1.0 can ship in January
with the fixes above. See §8.

## 2. PDF articles

### 2.1 What the code does today

- **The document information dictionary.** `PDFMetadata.read` (`Extraction/FileMetadata.swift`)
  reads three of its entries: **Title**, **Author** and **CreationDate**. It ignores:
  - Subject
  - Keywords
  - Creator and Producer
  - ModDate
  - the **XMP metadata stream**
- **Dates.** For a PDF fetched from the web, the creation date is dropped (`pdfArticle`),
  which is right: it's the file's date, not the paper's.
- **Placeholder titles.** `PDFMetadataTitle.isPlaceholder` catches "Microsoft Word - …",
  "untitled", and names ending in .doc, .docx or .pdf. It doesn't catch:
  - "main.dvi", "paper.tex", "Layout 1", "PowerPoint Presentation"
  - a title that's only a DOI or a manuscript number
- **Placeholder authors.** These are taken as authors: "Administrator", "Windows User",
  "Microsoft Office User", "user", "Owner".
- **Paper landing pages.** `PaperLink.landingPage` maps a PDF's link to its article page,
  whose `citation_*` tags hold the real title, authors, abstract, venue and DOI. It knows
  **arXiv, OpenReview, bioRxiv/medRxiv and the ACL Anthology**. An arXiv PDF saved as a
  file is found by the identifier printed down its first page.
- **Search.** `item_fts` indexes neither `typedFields` (authors, venue, DOI, abstract) nor
  the AI `keywords` column.
  - A paper is found by an author's name only when that name is also in its text.
  - A web article is often not found by its author's name at all.

### 2.2 What the PDF spec defines, and where each field goes

ISO 32000-2 defines two places for metadata:

- The **document information dictionary** (§14.3.3). PDF 2.0 deprecates it, but most
  files still carry it.
- The **XMP metadata stream** (§14.3.2). Where both are present, XMP is the
  authoritative one. Publishers' PDFs (Elsevier, Springer, IEEE, Wiley) put their DOI and
  journal there.

| Spec field | Read from | Laterwise field | Notes |
|---|---|---|---|
| Title | XMP `dc:title` (x-default), else Info `Title` | `ArticleFields.headline` | Skip placeholders (expanded list above) |
| Author | XMP `dc:creator` (an ordered list), else Info `Author` | `ArticleFields.author` | Split on ";", " and ", "&"; skip placeholder authors |
| Subject / description | XMP `dc:description`, else Info `Subject` | `abstract` for a paper, else `pageDescription` (the brief) | See the subject rules below |
| Keywords | XMP `dc:subject` (a bag), `pdf:Keywords`, else Info `Keywords` | **new** `ArticleFields.keywords: [String]` | Split on ";" and ","; drop a "Keywords:" label; 20 at most |
| DOI | XMP `prism:doi`, `pdfx:doi`, `dc:identifier`; a DOI in Subject | `ArticleFields.doi` | Then a DOI lookup (§2.4) |
| Journal | XMP `prism:publicationName`; a citation in Subject | `ArticleFields.venue` | |
| Date | XMP `prism:coverDate`, `prism:publicationDate` | `publishedAt` | Never CreationDate for a web PDF |
| Creator / Producer | Info | Not shown | Used only to spot placeholders (e.g. "LaTeX with hyperref") |

**Subject rules.** Publishers often put a citation in Subject rather than a summary, for
example "Journal of X, 123 (2024) 104567. doi:10.1016/…".

- When Subject holds a DOI, or reads as a citation (a journal name with a volume or year,
  under 200 characters, no sentence), it gives the **venue and DOI**.
- When it reads as prose (40 characters or more, with a sentence), it's the **brief**: the
  abstract for a paper, otherwise the page description shown under the title.

**Reading XMP.** PDFKit doesn't expose XMP. Read the catalog's `Metadata` stream with
`CGPDFDocument` (`CGPDFDictionaryGetStream` and `CGPDFStreamCopyData`) and parse its
RDF/XML with `XMLParser`. This is new code: `PDFXMP` in `Extraction`.

### 2.3 When the file says nothing: the first page

Many papers built with LaTeX have no Title at all (hyperref without `pdfusetitle`), and
papers downloaded from CNKI or Wanfang usually carry no metadata either. In that case,
read the first page's text:

- **Title.** The largest type in the top half of page 1. Use the font sizes from
  `PDFPage.attributedString`, and skip arXiv's sideways stamp and the running head.
- **Abstract.** The paragraph after "Abstract", "ABSTRACT", 「摘要」, 「要旨」 or 「概要」.
- **Keywords.** The line after "Keywords", "Key words", "Index Terms—" (IEEE), 「关键词」,
  「關鍵詞」 or 「キーワード」.
- **DOI and arXiv ID.** Found anywhere in the first page's text.

### 2.4 Mainstream platforms

Each source fills only what the ones above it left empty (`ArticleFields.filling(from:)`):

1. The article's landing page (`citation_*` tags)
2. arXiv ID → arXiv
3. DOI → Crossref
4. XMP
5. Info dictionary
6. First-page text

| Platform | PDF link | Landing page | Today | 1.1.0 |
|---|---|---|---|---|
| arXiv | `/pdf/<id>` | `/abs/<id>` | ✅ | — |
| OpenReview | `/pdf?id=` | `/forum?id=` | ✅ | — |
| bioRxiv / medRxiv | `….full.pdf` | without `.full.pdf` | ✅ | — |
| ACL Anthology | `….pdf` | `…/` | ✅ | — |
| ACM Digital Library | `/doi/pdf/10.1145/…` | `/doi/10.1145/…` | ❌ | Map; Crossref when the page is blocked |
| IEEE Xplore | `/stamp/stamp.jsp?arnumber=N` | `/document/N` | ❌ | DOI → Crossref (the page is rendered by script); "Index Terms" from page 1 |
| Springer Link | `/content/pdf/10.1007/….pdf` | `/article/10.1007/…` (`/chapter/` for books) | ❌ | Map |
| Nature | `/articles/<id>.pdf` | `/articles/<id>` | ❌ | Map |
| ScienceDirect (Elsevier) | `/science/article/pii/<PII>/pdfft…` | `/science/article/pii/<PII>` | ❌ | Map; the page blocks apps, so XMP DOI → Crossref |
| Wiley | `/doi/pdf/…`, `/doi/epdf/…`, `/doi/pdfdirect/…` | `/doi/…` | ❌ | Map; Crossref fallback |
| Taylor & Francis | `/doi/pdf/…` | `/doi/full/…` | ❌ | Map |
| SAGE | `/doi/pdf/…` | `/doi/…` | ❌ | Map |
| PubMed Central | `/articles/PMC…/pdf/….pdf` | `/articles/PMC…/` | ❌ | Map (both hosts) |
| PLOS | `/article/file?id=…&type=printable` | `/article?id=…` | ❌ | Map |
| MDPI | `…/<n>/pdf` | without `/pdf` | ❌ | Map |
| Frontiers | `…/pdf` | without `/pdf` | ❌ | Map |
| SSRN | `Delivery.cfm?abstractid=N` | `papers.cfm?abstract_id=N` | ❌ | Map |
| NeurIPS proceedings | `…/file/<hash>-Paper-….pdf` | `…/hash/<hash>-Abstract-….html` | ❌ | Map |
| PMLR | `/v<N>/<name>.pdf` | `/v<N>/<name>.html` | ❌ | Map |
| CVF Open Access (CVPR, ICCV) | `/content/…/papers/<x>.pdf` | `/content/…/html/<x>.html` | ❌ | Map |
| AAAI and other OJS journals | `/article/download/N/M` | `/article/view/N` | ❌ | Map (one rule covers thousands of OJS journals) |
| J-STAGE (Japan) | `/article/…/_pdf` | `/article/…/_article` | ❌ | Map |
| CNKI 知网, Wanfang 万方 (China) | Sign-in download | — | ❌ | First-page 「摘要」 and 「关键词」 |
| Semantic Scholar, ResearchGate | PDF only, or blocked | — | ❌ | DOI or arXiv ID from the text |

- **DOI lookup.** Send only the DOI to `api.crossref.org/works/<doi>`, as the book scan
  sends only an ISBN. Use a generic User-Agent with no personal details. Crossref gives the
  title, authors, journal, date and often the abstract (JATS: strip its tags), so it covers
  publishers whose pages turn apps away.
- **Rule location.** The mapping rules go in `PaperLink.landingPage`. They're pure
  functions, each tested by a URL pair.

### 2.5 Keywords in search and on the item

- **Search.** Make keywords searchable (§4), together with the authors, venue, DOI,
  publisher, a paper's abstract, and the AI keywords.
- **On the item.** In the item view, show a paper's keywords as chips under the abstract.
  Tapping a chip searches for it.
- **Semantic search.** Add the authors, keywords and abstract to `embeddingText`.

## 3. Book scans

### 3.1 Accuracy review: what reads wrong today

The reading itself is well set up:

- It reads the full-size scan, before the picture is made smaller to keep.
- It uses three readers: Vision's document reader, its text reader (accurate, with
  language correction and small type), and Live Text.
- It reads again in the page's own language when that differs from the person's.

The losses come after the reading:

| # | Problem | Where | Effect |
|---|---|---|---|
| B1 | **Pages after about 30,000 characters are dropped.** The item's text is read back from the PDF by `PDFText.extract`, which stops at 30,000 characters. | `PDFText.defaultMaxCharacters` | In a 15–20 page Pro scan, the last pages aren't searchable and are missing from "Text on the Pages" |
| B2 | **The text goes through the PDF and back.** It's drawn into the PDF's invisible layer, shrunk to fit each line's box (down to 0.5 pt), then read out again by PDFKit. | `BookPageSheet.line(_:fitting:)`, `PDFText` | Tiny type can come back with merged or split words, and spaces between Chinese characters |
| B3 | **Two columns, and spreads, are read across.** The document reader returns lines in reading order, and `PagePictureReader.lines` re-sorts them top to bottom. | `PagePictureReader.lines(picture:)` | Two-column pages and photos of an open book interleave their columns |
| B4 | **Lines are misplaced in the PDF.** When Live Text's lines don't match Vision's one for one (Live Text reads a paragraph as one line), the lines are spread evenly down the page. | `BookPageSheet.placed` | Selecting, highlighting or finding a word in the PDF marks the wrong place |
| B5 | **Words split by hyphens aren't joined.** "infor-" at a line's end and "mation" on the next stay two words. Lines aren't joined into paragraphs. | Nowhere yet | Searching "information" misses it; the text reads choppily |
| B6 | **Running heads and page numbers stay in the text.** | Nowhere yet | Noise in search and in the text |
| B7 | **Front-matter page numbers aren't recognized.** "xii" and "iv" aren't read as page numbers. | `BookPage.pageNumber` | The scan's title says "· 3 pages" rather than "· pp. xii–xiv" |
| B8 | **Some languages are missing.** Korean, Italian and Portuguese aren't in the list Live Text is given. | `LiveText.languages` | Weaker reading for PRD P6 languages |
| B9 | **Chinese and Japanese words aren't found mid-sentence.** | `item_fts` (unicode61) | See §4. Searching 依恋 doesn't find 成年人的依恋关系 (tested in SQLite) |

**Fixes:**

- **Keep the reading (fixes B1 and B2).** Save each page's reading with the scan as a
  `transcript` attachment (`AttachmentRole.transcript` exists already), as
  `1-pages.json`. Each page has its printed number, its lines (text, box, confidence) and
  its reading order. The Ingestor sets `contentText` from it, with no cap for book scans,
  rather than reading the PDF back. Old scans keep working from their PDF.
- **Keep the reading order (fixes B3).** Keep the document reader's order. Sort by top only
  within a column.
- **Place lines by matching (fixes B4).** Match each Live Text line to the Vision lines it
  covers by text, not by index. Split a paragraph across those lines' boxes, so the
  invisible layer sits under its words.
- **Normalize the text (fixes B5 and B6).** Add `PageTextLayout` in `Extraction`. It's
  pure Swift, so CI can test it. It joins lines into paragraphs:
  - Joins words split by a hyphen: drop the hyphen when the joined word is a word
    (`UITextChecker` or `NSSpellChecker`), else keep it.
  - Joins Chinese and Japanese lines without a space.
  - Drops a running head that repeats across pages, and the page number.
- **Small fixes (B7 and B8).** Accept roman numerals at a page's foot or head. Align the
  language list with PRD P6.
- **Scanning tip.** Add to the scan sheet: "Scan one page at a time, pressed flat". There's
  no public API to flatten a curved page, and lines near the spine read worst.

**Measuring it.** Build a set of 30 page photos with their true text:

- English, Simplified Chinese, Japanese (horizontal and vertical 縦書き)
- two columns, footnotes, a curved page near the spine

Vision's readers and Live Text both run on macOS, so a test on the CI runner can compute
the **character error rate** and fail if it rises. Targets:

- 1% or less for clean English pages
- 2% or less for Chinese and Japanese horizontal text

Vertical Japanese is measured but has no target in 1.1.0: test it on a device first.

### 3.2 Exporting the text as a reading PDF

**What.** Add **Export Text as PDF** to the "Text on the Pages" section and to the scan's
Share menu. It's a real text PDF, set in a reading typeface, not pictures of pages. Also add
**Copy Text** and **Export as Markdown**, built from the same layout.

**How the PDF is organized:**

| Part | Content |
|---|---|
| File name | `<Book> — pp. 42–45.pdf` (the scan's title; "p. 42" for one page, "3 pages" without numbers) |
| Document info | **Title** "Thinking, Fast and Slow — pp. 42–45"; **Author** the book's author (from the ISBN lookup); **Subject** "Text of pages 42–45, scanned 5 December 2026"; **Keywords** the book, its author and its group; **Creator** "Laterwise" |
| Page | A5 portrait (148 × 210 mm). Margins: 18 mm at the sides, 20 mm at the top and bottom. Reads well on iPhone and iPad, and prints two-up on A4 or Letter |
| Title block (top of page 1) | The book's title (serif, 22 pt, semibold), its author (13 pt), "Pages 42–45 · Scanned 5 Dec 2026" (10 pt, grey), a thin rule. Then the person's note, if any, in a light box |
| Body | Paragraphs from `PageTextLayout`, in a serif at 11.5 pt with 1.45 line spacing and 6 pt between paragraphs. Fonts: New York for Latin, Songti SC for Simplified Chinese, Songti TC for Traditional, Hiragino Mincho for Japanese |
| Headings | A line in larger type, shorter than half the width (a chapter or section title), set at 14 pt semibold |
| Book page markers | A small grey "p. 43" in the outer margin, beside the line where the book's page 43 begins. A paragraph that runs over to the next book page stays one paragraph |
| Outline | One bookmark per book page ("p. 42", "p. 43"), so the sidebar of a PDF reader jumps to it |
| Running head and footer | From page 2: the book's title in small grey at the top. "2 / 5" at the foot of every page |
| Your highlights (optional) | Highlights made on the scan appear as highlights in the text. A closing "Your highlights" list gives each one with its page |

**How it's built:**

- A cross-platform `ReadingPDF` renderer that runs on both iOS and macOS. It uses Core Text
  (`CTFramesetter`) into a `CGContext` PDF. Core Text embeds only the glyphs the PDF uses.
- It lays out the saved reading (§3.1). For older scans without one, it falls back to each
  PDF page's text.
- It's an export, made on demand. Nothing is stored, and AI isn't used: the words are the
  page's.
- **Later, not in 1.1.0: Edit Text.** The person corrects the reading before exporting. The
  correction is kept as a user field, which AI never overwrites.

## 4. Search fixes behind both

**Make search find:**

- the authors, venue, DOI, publisher and PDF keywords (`typedFields`)
- a paper's abstract
- the AI keywords

**Make Chinese and Japanese words searchable mid-sentence.** SQLite's `unicode61` tokenizer
treats a run of Han or kana characters as one token. So a prefix search finds only the
start of a sentence:

- "成年人" matches 成年人的依恋关系
- "依恋" does not

**Approach.** Add a migration, `v8-search`:

- Add `item.searchFacets`: the fields above, as text. It's derived, recomputed when the item
  is processed.
- Add `item.searchSegmented`: the title, text, OCR text and content text with Chinese and
  Japanese segmented into words by `NLTokenizer` (on device), with spaces between them.
- Recreate `item_fts` with these two columns and rebuild it once. A synchronized FTS5 table
  can't gain columns in place.
- The query is segmented the same way, so 依恋 is a word of its own on both sides.
- `highlight_fts` gets the same segmentation.
- Existing items are filled by a one-time background job after the update. It's derived
  data, so it's safe to recompute.

**Why not trigrams.** The `trigram` tokenizer needs three or more characters. Most Chinese
words are two.

## 5. From the handoff

### 5.1 Review prompt

`ReviewPrompt` exists. It asks after 3 days of use and 2 successes, at most once per
version and once in 120 days. Today only two things count as a success:

- finishing a Next Actions prompt
- getting through the Weekly Review

**Add these successes:**

- opening a price-drop alert, or a price reaching its target
- a trip reminder opened
- the **10th save** (counted once)
- a book scan saved
- **Decide** in Compare

**Never ask:**

- on first launch (the 3-day rule already ensures this)
- in the middle of a capture or a purchase

The system also limits the prompt to three times a year.

### 5.2 Redeem Code

- **Where.** In the paywall footer, next to Restore Purchases, and in Settings › Laterwise
  Pro: **Redeem Code**.
- **How.** It opens Apple's sheet with `.offerCodeRedemption(isPresented:)` (iOS and macOS).
  On completion, `ProAccess` refreshes from `Transaction.updates`.
- **Codes.** Create them in App Store Connect: one-time codes for press and reviewers,
  custom codes for campaigns.
- **Check first.** Confirm in App Store Connect that the lifetime purchase can take offer
  codes too, not only the subscriptions.

### 5.3 Screenshots search, Photos-style

**Status: built** (`ScreenshotSearchView` in `Features/ScreenshotRescueView.swift`). To check
by eye before release.

The Screenshots screen's search field becomes a **Search** button (⌘F on Mac). It opens a
search screen of its own:

| State | Top | Bottom |
|---|---|---|
| Searching | "Search" title on the left; **Select** on the right | Search field with **Cancel** |
| Selecting | **Select All** (Deselect All once all are chosen) on the left; **Cancel** on the right | Search field with a **Trash** button, grey until something is selected |

**Behavior:**

- **All results.** Every match is in one grid, with no sections and no "Show All". The grid
  is in a scroll view, which loads pictures as they come into view, so a large library
  stays smooth.
- **Trash.** Shows the delete prompt Select mode uses: Move to Trash and Delete from Photos,
  or Move to Trash Only.
- **Cancel.**
  - In the bottom bar, it goes back to the Screenshots screen.
  - In the top bar, it ends selecting.
- **Bars.** On iPhone, the navigation bar and the tab bar are hidden while searching. The
  search field opens with the keyboard up.
- **Per-kind pages.** "Show All" pages keep their own search for now.

### 5.4 Compare view polish

**Status: built**, from the Dec 6 handoff (`Laterwise_Compare_polish_handoff.md`):

| # | Change | Where |
|---|---|---|
| 1 | New comparison groups are named after the product, without "Compare:". The name is the words all the products' names share, with the brand before them, at most 40 characters and 6 words (Chinese and Japanese: 20 characters). It leaves out shop suffixes and shop codes. The "Compare: %@" string is removed | `ProductMatching.groupTitle` |
| 2 | A Brief no longer renames a comparison group, meaning a group with 2 or more products, as its screen shows them. Other automatic groups still take the Brief's title, and `userTitle` always wins. Groups already renamed stay as they are | `GroupRepository.saveBrief`, `ProductMatching.isComparison` |
| 3 | The header's name is at most 2 lines. Check Prices is always under "3 items", with its result under it | `GroupDetailView`, `GroupHeader` |
| 4 | Each row leads with the shop ("Sephora", "Amazon", "Walmart"). The product's distinguishing words (variant, size, shade) are on one grey line below | `ShopName` (new), `ProductMatching.distinctiveName`, `ComparisonRow` |
| 5 | The per-row refresh button is gone. One shop is checked from the long-press menu or a swipe | `ComparisonSection` |
| 6 | Dearer rows show the gap from the cheapest ("+$4.20", grey), only in the same currency. "Lowest" and "Under target" are as before | `ProductMatching.priceGap`, `ComparisonRow` |

**Related fixes:**

- **Descriptions.** HTML is taken out of product and page descriptions. This also cleans
  up those saved before, as shown in Later (`PageText.withoutTags`).
- **Shop codes.** Trailing shop codes are taken out of product names ("Lip Sleeping Mask
  P420652"). Model numbers stay (`ProductName.withoutShopCode`).
- **Brief.** A comparison's Brief says "3 shops; Sephora and Amazon are cheapest at $18.00."
  and lists each shop's price and gap, worked out from the saved prices. This holds with the
  on-device model too, which no longer restates prices (`ComparisonBrief`).

**To check by eye:**

- iPhone at the default and the largest accessibility text size
- iPad and Mac
- Japanese and Chinese
- a long product name
- 2 shops, and 4 or more
- mixed currencies
- before and after the Brief

### 5.5 Price chart dates

The chart's x axis uses Swift Charts' default labels, which in Japanese are 「11月9日」 and get
truncated. Use short numeric dates with fewer marks:

```swift
.chartXAxis {
    AxisMarks(values: .automatic(desiredCount: 4)) {
        AxisGridLine()
        AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
    }
}
```

This gives "11/9" in Japanese, Chinese and US English, and "9/11" where the day comes first.

## 6. Testing

- **Unit tests (Swift Testing, on the CI runner).**
  - subject classification
  - keyword splitting
  - XMP parsing, on fixture PDFs made in the tests with Info and XMP
  - first-page title, abstract and keywords
  - every landing-page rule, as a URL pair
  - Crossref JSON parsing
  - `PageTextLayout`: paragraphs, hyphens, CJK joining, running heads
  - roman page numbers
  - CJK search (依恋 is found mid-sentence)
  - search facets: an author is found
  - the reading PDF: its title, author, subject and keywords, outline entries, and the
    text read back from it
- **OCR regression.** The 30-page set from §3.1, with the character error rate in CI.
- **Manual QA list.** One real PDF per platform in §2.4, saved by link and as a file, on
  iPhone and Mac. For each, check the title, authors, brief and keywords, and that search
  finds it by an author and by a keyword.
- **Book scans on device.** A 20-page English scan (all of it searchable, B1), a
  two-column page, a Chinese and a Japanese book, and the export opened in Books, Files and
  Preview.
- **Migration.** Upgrade a 1.0.2 library with 5,000 items and check:
  - the index rebuild finishes in the background
  - search works throughout
  - sync is undisturbed (the new columns are derived and local)
- **Warnings.** None (`scripts/check-warnings.sh`). Every new file starts with the copyright
  header.

## 7. Timeline

Apple's review slows over the holidays, so 1.1.0 is aimed at mid-January. A 1.0.3 before
the holidays is optional (see §8).

| Week | Work |
|---|---|
| Dec 7–11 | Quick fixes: chart dates, Redeem Code, review moments, B1 (no page lost), B3, B7 |
| Dec 14–18 | PDF metadata: XMP, subject and keywords, first-page fallbacks; landing-page rules |
| Dec 21 – Jan 1 | Search migration (facets and CJK); Crossref; book scan reading kept, `PageTextLayout` |
| Jan 4–8 | Reading PDF export; Screenshots search redesign; Compare polish |
| Jan 11–15 | QA (manual list, OCR set, migration); localization (ja, zh-Hans, zh-Hant strings); App Store text and screenshots |
| Jan 18 | Submit 1.1.0 |

**What's new (draft, for the App Store):**

- PDFs show their title, authors and summary, from arXiv, ACM, IEEE, Springer, Nature,
  ScienceDirect, PubMed Central and more.
- Search finds a paper by its keywords and authors.
- Search finds Chinese and Japanese words anywhere in what you saved.
- Book scans read more accurately, and every page is searchable.
- New: export the text of scanned pages as a clean, readable PDF.
- A redesigned Screenshots search, and a Redeem Code button for offer codes.

Pro features are labelled Pro in the listing, as always: saving more than one page per
scan, price comparison and the price watch.

## 8. Decisions needed

1. **Work release.** Should the AI-sessions "Work" release (Friday Recap) move from 1.1 to
   **1.2**? The plan assumes yes, and `prd.md` and `product_strategy.md` would be updated to
   match.
2. **Free or Pro: reading PDF export.** Recommended **Free**, for the pages a scan saved.
   Free already saves one page per scan, so the Pro reason to upgrade (whole scans) stays,
   and the feature is easy to show off.
3. **Crossref lookups.** Should Laterwise send a paper's DOI to Crossref? It's only the
   DOI, as the book scan sends only the ISBN, and it would be said in the privacy notes.
   Recommended yes.
4. **1.0.3 before the holidays.** Should the quick fixes from Dec 7–11 (chart dates, the
   lost book-scan pages) ship as 1.0.3 before the holidays? Recommended only if a review
   slot is available by about Dec 17.
