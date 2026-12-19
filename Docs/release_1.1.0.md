# Release 1.1.0 plan

1.1.0 follows 1.0.2. It's a quality release built around two improvements people will notice:

1. **PDF articles.** Every PDF saved should show its own title, authors and summary, and its
   keywords should be searchable.
2. **Book scans.** The scanned text should be accurate, searchable in every language, and
   exportable as a real, readable text PDF.

The rest comes from the 1.0 handoff's next jobs and from use:
- an in-app review prompt at good moments
- a Redeem Code button
- the redesigned Screenshots search
- Compare polish
- the Japanese price chart's truncated dates
- three shopping fixes (§5.6–5.8): Amazon variants' prices, Sephora app variants, and
  Shopify shops' pictures
- a product's variant (style, size, shade) shown where the shop says it, and the same
  variant fixes for other shops' links (§5.10)
- two price-watch features that set Laterwise apart: back-in-stock alerts and a Watching
  widget (§5.11–5.12)
- **offline reading** of saved articles, in a reader of Laterwise's own, with highlights
  that reach Safari (§5.13; agreed Dec 7)

Status: **scope agreed** (Dec 6; offline reading added Dec 7, which moves the submission to
about Feb 8). The decisions are recorded in §8, and the progress of every job is tracked in §0.

## 0. Jobs and progress

One row per job. Status is one of:
- **Not started**
- **In progress**
- **Built**: on the branch, with CI green; checks by eye still to do
- **Done**: built and checked

The branch is `claude/charming-meitner-rpiw05`. Update this table as jobs move.

| ID | Job | Section | Size | Status |
|---|---|---|---|---|
| **A** | **PDF articles** | | | |
| A1 | Read Subject, Keywords and XMP (`PDFXMP`); placeholder titles and authors | §2.1–2.2 | M | Built (Dec 10) |
| A2 | Subject rules: a citation gives venue and DOI, prose gives the brief | §2.2 | S | Built (Dec 10) |
| A3 | First-page fallbacks: title, abstract, keywords, DOI and arXiv ID | §2.3 | M | Deferred to 1.2 (Dec 10): a guess from the first page risks a wrong title; landing pages, Crossref and XMP cover most papers |
| A4 | Landing-page rules for about 20 paper platforms | §2.4 | M | Built (Dec 10) |
| A5 | DOI lookup on Crossref, said in the privacy notes | §2.4 | S | Built (Dec 10) |
| A6 | Keywords as chips on the item; authors, keywords and abstract in semantic search | §2.5 | S | Built (Dec 10) |
| **B** | **Search** | | | |
| B1 | Search facets: authors, venue, DOI, publisher, PDF and AI keywords, abstract | §4 | S | Built (Dec 10) |
| B2 | Chinese and Japanese words found mid-sentence (segmented index); migration `v8-search` and backfill | §4 | M | Built (Dec 10): overlapping character pairs, not word segmentation (§2.6) |
| **C** | **Book scans** | | | |
| C1 | Keep the reading with the scan; the item's text from it, every page (fixes B1 and B2 of §3.1) | §3.1 | M | Built (Dec 7) |
| C2 | Keep the reading order: two columns, spreads (B3) | §3.1 | S | Built (Dec 7) |
| C3 | Place each line under its words in the PDF (B4) | §3.1 | S | Built (Dec 7) |
| C4 | `PageTextLayout`: paragraphs, hyphens, Chinese and Japanese lines, running heads (B5, B6) | §3.1 | M | Built (Dec 7) |
| C5 | Roman page numbers, the language list, the scanning tip (B7, B8) | §3.1 | XS | Built (Dec 7) |
| C6 | OCR regression set and character error rate in CI | §3.1 | M | Built (Dec 7) |
| C7 | Export Text as PDF (Free), Copy Text, Export as Markdown | §3.2 | M | Built (Dec 7) |
| **D** | **From the handoff** | | | |
| D1 | Review prompt at more good moments | §5.1 | S | Built |
| D2 | Redeem Code in the paywall and Settings | §5.2 | S | Dropped (Dec 10) |
| D3 | Screenshots search, Photos-style | §5.3 | M | Built |
| D4 | Compare polish: the six handoff items and the three related fixes | §5.4 | M | Built |
| D5 | Price chart dates as short dates | §5.5 | XS | Built |
| **E** | **Shopping fixes** | | | |
| E1 | Amazon: a variant chosen in the app keeps its own price | §5.6 | S | Built |
| E2 | Sephora app: each shade or size shared is its own product | §5.7 | M | Built |
| E3 | Shopify shops (LANEIGE US, Sol de Janeiro): pictures, and the chosen variant's price | §5.8 | S–M | Built |
| E4 | A product's variant (style, size, shade) read and shown | §5.10 | S–M | Built |
| E5 | Other shops' variant links (Target, eBay, Zara, Ulta, Wayfair…) and stale Safari pages | §5.10 | S | Built |
| E6 | Back-in-stock alerts (Pro, with the price watch) | §5.11 | S | Built (Dec 7) |
| E7 | Watching widget for the Home and Lock Screen (Pro, with the price watch) | §5.12 | S–M | Built (Dec 7) |
| **O** | **Offline reading** | | | |
| O1 | Reading copy of each saved article: clean HTML, small pictures, no scripts | §5.13 | M | Built (Dec 8) |
| O2 | Reader view (iPhone, iPad, Mac): type, themes, place kept, works offline | §5.13 | M | Built (Dec 8) |
| O3 | Articles open in the Reader; "Available offline" shown; copies made for articles saved before | §5.13 | S | Built (Dec 8) |
| O4 | Highlights in the Reader: shown, jumped to, added; Safari shows them online | §5.13 | M | Built (Dec 8) |
| O5 | Keeping copies current: Update Saved Copies (Monthly by default; Pro) and Refresh Copy | §5.13 | S–M | Built (Dec 8) |
| O6 | Highlights found again in an updated copy; ones no longer there kept and marked | §5.13 | S | Built (Dec 8) |
| O7 | Storage: size shown, Remove Offline Copies, cellular setting, iCloud copies | §5.13 | S | Built (Dec 8) |
| **G** | **Dec 8 device test** | | | |
| G1 | Item screen: Share and Pin bottom left, Open bottom right; no title in the bar; a highlight tapped opens the page at it | §5.14 | S | Built (Dec 8) |
| G2 | Pin: pinned items head Later | §5.14 | S | Built (Dec 8) |
| G3 | Open Articles In: Safari by default (Reader again since G6); Download on Cellular on by default | §5.14 | XS | Built (Dec 8) |
| G4 | Copies: a paper (arXiv) whole, with its formulas; a highlight on a saved article brings its page | §5.14 | S | Built (Dec 8) |
| G5 | Quiet hours and the Weekly Review at any minute | §5.14 | XS | Built (Dec 8) |
| G6 | Reader by default again; a short copy gives way to the page and is made again; Open Page and "Something missing?" in the Reader; a highlight opens the Reader at it; Open says Read | §5.15 | S | Built (Dec 9) |
| G7 | Safari: a PDF saved from the toolbar at once; the share sheet no longer reuses a saved PDF, and says when it fills one in | §5.16 | S | Built (Dec 9) |
| G8 | Copies: a story in parts (Medium) whole | §5.16 | XS | Built (Dec 9) |
| G9 | A page's description where it gives none; a paper's web page (arXiv HTML) with its authors and abstract | §5.16 | S | Built (Dec 9) |
| G10 | Widgets: solid background; tinted and clear Home Screens | §5.16 | XS | Built (Dec 9) |
| G11 | Safari: the share sheet saves the PDF in front, never one before it | §5.17 | S | Built (Dec 9) |
| G12 | Saved PDFs open offline: a PDF's link keeps its PDF | §5.17 | S | Built (Dec 9) |
| G13 | Settings › Offline Copies: list by site, sizes, select, delete | §5.17 | S | Built (Dec 9) |
| G14 | Button colours: bar buttons monochrome, accent in content, red only to delete | §5.18 | XS | Built (Dec 9) |
| G15 | Next Actions: a reminder shows as its item, its time on one line | §5.18 | S | Built (Dec 9) |
| G16 | Words and pages from Safari never go to the page before | §5.19 | S | Built (Dec 9) |
| G17 | Same site: a canonical link left from the article before is never trusted | §5.19 | S | Built (Dec 9) |
| G18 | The colour bar and highlights in Safari when the extension answers late | §5.20 | S | Built (Dec 9) |
| G19 | Open Page from the Reader opens the page at the highlight | §5.20 | S | Built (Dec 9) |
| G20 | A story is titled by the headline it shows (Medium's search-engine titles) | §5.20 | S | Built (Dec 9) |
| G21 | A page shared without its link: found by the Safari extension's note, never saved as its title | §5.20 | S | Built (Dec 9) |
| G22 | Open Page from the Reader shows the item's highlights; the extension asks until answered | §5.20 | S | Built (Dec 9) |
| G23 | Highlights on a page in Safari follow changes made in Laterwise, and survive a reload | §5.20 | M | Built (Dec 10) |
| G24 | A page Safari shares with no link is saved as the tab in front, never a PDF opened before it | §5.20 | M | Built (Dec 10) |
| G25 | The toolbar button always answers on the page; every tap and refused save logged | §5.20 | S | Built (Dec 10) |
| G26 | The Safari extension's background runs as a non-persistent page, not a service worker | §5.20 | S | Built (Dec 10) |
| G27 | Nothing a page holds can stop the Safari extension: clean text, bounded work, calls that time out | §5.20 | M | Built (Dec 10) |
| G28 | A colour chosen on a page always gets an answer, and each step of its save is logged | §5.20 | S | Built (Dec 10) |
| G29 | A highlight sends the page copy once per page, not every time; the page script runs once per page | §5.20 | S | Built (Dec 10) |
| G30 | The share script sends no nulls (Safari dropped all its results for one); a page shared without them keeps its headline and a product's shown price | §5.20 | S | Built (Dec 10) |
| G31 | Pre-release review: debug notes only to debug builds; the copy task's expiration handler set first; version 1.1.0 (11); What's New to what's built | §5.20 | XS | Built (Dec 10) |
| G32 | Second pre-release review (papers, search, details layout): keyword chips as buttons; journals from a Subject only beside a DOI or by name; short CJK titles kept; Keywords section for papers only | §5.20 | XS | Built (Dec 10) |
| G33 | Formulas in highlights read on one line (Safari, share sheet, Reader, the copy's text); old ones still found and shown on one line | §5.21 | S | Built (Dec 10) |
| G34 | Mac Reader in a window of its own (resizable, full screen, restored), Open Page in its toolbar | §5.21 | S | Built (Dec 10) |
| G35 | Reader for long reading and papers: equations, tables, code, figures, Increase Contrast; time left; bars hide while reading (iPhone, iPad) | §5.21 | S | Built (Dec 10) |
| G36 | Mac dates read as on iPhone ("Jan 1, 2027") with a calendar, not "2027/ 1/ 1" | §5.21 | XS | Built (Dec 10) |
| G37 | Reader Appearance panel fits on Mac and iPhone: equal tiles instead of segmented controls | §5.21 | XS | Built (Dec 10) |
| G38 | Reader: display formulas scroll sideways at large text instead of overlapping; MathML text keeps its spaces | §5.21 | XS | Built (Dec 11) |
| G39 | Pre-release review of G33–G38: old symbol-per-line highlights are joined only when their short lines carry a formula's marks (a list of short words, numbers or CJK words stays as saved); the Reader's bars don't hide while VoiceOver or Switch Control is on; the Mac Reader window comment matches its behaviour | Done |
| G40 | Debug builds on the Mac: Settings › General › Debug › App Language (System, English, 简体中文, 繁體中文, 日本語, Deutsch, Français, Español) sets the app's own `AppleLanguages` and offers Relaunch Laterwise; extensions keep the Mac's language. Not in release builds | Done |
| G41 | Mac Reader toolbar: Open Page is a toolbar button in its own group (was a link sharing the icons' group, its words touching the group's edge). iPhone and iPad unchanged | Done |
| G42 | Reader: a display formula wider than the column is set smaller to fit (down to 70% of the text), measured again when the text size, window or math font changes; one still wider scrolls sideways with its right edge fading while there's more to see (G38 scrolled with no sign there was more) | Done |
| G43 | Pre-release review of G39–G42: formula fitting measured every formula in turn, each forcing a layout (about 200–300 ms per text-size change on a page of 450 formulas in a desktop browser). Now all are measured in one pass from the width of what's inside each formula, and only those whose size changes are set: about 60–80 ms, most of it the relayout itself. It refits only when the window's width changes, not when the bars hiding change its height | Done |
| G44 | Pre-release review: no code issues found since G43. What's New (§7) now lists the Reader for papers and the Mac Reader window; §7 notes where the release stands | Done |
| G45 | Open Page slow on papers with formula highlights (Dec 14, all devices). Open Page opens a link naming each highlight's words (`#:~:text=`) so Safari marks them itself; Safari looks for every one before it shows the page. A formula's words (Greek, ≤, 𝑥, superscripts, or the old symbol-per-line copy) never match the page as written, because the page draws them as MathML, and terms like "n" start thousands of candidate matches in a long paper, so Safari searched the whole page again and again. `TextFragment` now leaves formulas out: a highlight with one is looked for by its longest run of plain words, else the plain words just before it (`standIn`); context words are trimmed to plain words; a single-letter term is never used. A link names at most 5 highlights (was any number in 8,000 characters); the Safari extension still draws all of them in their colours. If the chosen highlight has nothing plain to look for, the page opens at its top rather than at another highlight. Greek prose, ™, ℃, № and arrows count as words, not formulas. Applies to Open Page (Reader and item), Open at Highlight and an item's own anchor link, which are all built again from the quote, so existing highlights are covered. Tests: `aFormulaIsLookedForByThePlainWordsBesideIt`, `greekWordsAndTrademarksAreNotFormulas`, `aLinkNamesAtMostFiveQuotes`. Not reproducible here (no Safari); cause inferred from the WebKit text-fragment search and the log, which shows Laterwise itself idle. Review before release: where a quote has nothing plain to look for, the fallback was the link saved with it, which can carry an older (formula) directive; it is now that link without any directive (`TextFragment.withoutDirective`), for an item's anchor link and for new highlights and captures. Known trade-offs: Safari's own brief mark falls on the stand-in words, not the formula, until the extension draws the highlight; without the extension, only the first five highlights are marked. Build 14. | Done |
| G46 | Figures missing from Reader copies (Dec 14: an arXiv HTML paper, an Apple research article). Neither page could be fetched from here to confirm which case each is, so the copy now handles each way a page hides its figures, and debug builds log why a picture wasn't kept. `ReaderHTML.recoverPictures`, run before pruning: a `<picture>`'s `<img>` without a set takes its first any-screen `<source>`'s (it was dropped with the sources); a `<button>` that enlarges a figure (in a `<figure>`, named for zooming, or holding a picture sized as a figure) gives just its pictures, not its small icon; other buttons (a carousel's arrows, sharing) are still dropped whole (review); a `<noscript>` picture is used where nothing beside it has an address of its own (a placeholder swapped by a script, as `next/image` and Gatsby write). Drawings (SVG files) are kept as they came, sized from `width`/`height` or `viewBox`, shown through `<img>` (no scripts, nothing loaded), not icons under 64 px or drawings over 3 MB (`ReaderPicture.drawing`). Pictures are requested as Safari requests them (`fetchPicture`: `Accept` for pictures, the page's origin as `Referer`, one retry after 429/503), since many sites refuse pictures to requests from nowhere. Safari's and the share sheet's copy of the page now keep `<noscript>` for this. Debug log: "⏱ reading copy pictures <site> found N kept M not kept: status 403 ×2, …". Not covered: a figure drawn inline as `<svg>` in the page (LaTeXML's TikZ pictures), still left out. Existing copies get their figures when made again (Refresh Copy). Tests: `figuresThePageHidesAreFound`, `aDrawingIsKeptWithItsSize`, `aCopyKeepsADrawnFigure`. | Done |
| G47 | Figures still missing on the Mac (Dec 15 log: arXiv "found 0", Apple ML "found 2" (its hero and banner, not the charts), Apple Newsroom "found 0"). The three pages' markup, fetched once through a temporary CI job, showed three causes G46 didn't cover. **arXiv:** figures are `<object type="image/svg+xml" data="…svg" width height>`, dropped with all objects; `recoverPictures` now turns an `<object>` typed as a picture (or whose file is one) into an `<img>` with its size, and `ReaderPicture.drawing` reads sizes in points (LaTeX's). **Apple Newsroom:** every photo sits in a `div.image-sharesheet` (galleries in `figure.image-shareheet-gallery`), pruned as sharing; `prune` keeps a frame named that way when it is, or is in, a `<figure>` and holds a `<picture>` or a picture with a set or a figure's size (a sharing bar's icons in a figure still go). **Apple ML research:** charts are drawn by the page's script (inline SVG), so the page as fetched has empty figures and Safari's page had its `<svg>`/`<canvas>` removed; the Safari extension and the share sheet now keep a drawing in a figure or chart frame, at least 160×100 on screen, as an `<img data-laterwise-drawing src="data:…">` (SVG with the page's colours and type inlined, or a canvas's PNG), at most 12 and 400 KB in all, within 250 ms, and the page without them if they'd take it past 1 MB. `ReaderHTML.drawnFigure` accepts only those marked addresses (a page's own `data:` placeholders stay out), and `ReadingCopyMaker` reads them in place, fetching nothing. Not covered: a chart drawn after the page is saved, or one in a page the app fetches itself (it has no script to draw it). Existing copies need Refresh Copy, and an Apple ML research page needs saving again from Safari. |
| G48 | Dec 15 Mac test: arXiv figures and Newsroom photos now show; the Apple ML research page still had none ("found 0"). Rendered in a browser through a temporary CI job (since removed): its charts are SVG (visx) that the page draws only when each is scrolled into view, so a page saved before reading holds empty figures; scrolled through, the capture kept 7 of its 8 charts. The Safari extension now sends the page's copy again with a highlight when the page has drawn more figures than the copy it sent held (`laterwiseDrawableCount`), and the app remakes the copy from it, as it does for any page Safari sends; the toolbar button always sends the page as it is. A page saved and never scrolled has no charts to keep. Also: arXiv's margin notes from a journal's LaTeX template (`ltx_note ltx_role_shortheadings`, `ltx_role_firstpage`: "††shortheadings: Title / Author††firstpage: 1" in the copy) are left out; a paper's footnotes, endnotes and thanks stay. |
| G49 | Dec 15 Mac test: both Safari saves (www.apple.com right after a selection, and the Apple ML page) reached Laterwise with no page and no selection ("0 KB of page, highlight false"), so the charts on screen never reached the copy. Ran content.js's capture on the real pages in Chromium and in WebKit (temporary CI job, since removed): 4–39 ms, with the selection, the page, and 7 charts once scrolled, so reading the page works; the request from the toolbar or menu, or its answer, didn't get through on the Mac. Now `background.js` asks content.js directly (`scripting.executeScript` calling `window.__laterwiseCapture` in the script's own world) when the message gets no usable answer, before and after running content.js again; a failed read gives its reason (`captureError`) instead of nothing. Development builds log how each save read its page ("toolbar, message", "menu, asked directly", "can't run here", the error). A chart the page never drew (not scrolled to) still can't be kept: the copy has its text description. | Done |
| G50 | Dec 15 Mac test (build before G49): the one highlight on the Apple ML page sent the page at 46 KB, as it is before any chart is drawn; the charts were scrolled to afterwards and nothing sent the page again. Worse, a copy made from Safari's page was never replaced by a later one (`Ingestor.adoptSourcePage` kept it), so G48's "a later highlight brings the charts" couldn't work. Now: (1) a Safari copy records the figures it kept that the page drew (`ReadingCopy.drawingCount`), and a later page from Safari replaces it only when it has more drawn (`data-laterwise-drawing`); (2) after a save that carried the page, content.js sends the page again by itself, 2 s after scrolling stops, when the page has drawn more figures than the copy sent had (at most 6 times a page, top frame only); (3) that update is a capture flagged `pageUpdate`: the Ingestor only hands its page to the saved item's copy (nothing added, brought back or noted) and lets it go for a page not saved; (4) the page hears a save's result directly too (`window.__laterwiseSaved`) where the message doesn't arrive. Checked in Chromium: nothing sent while no chart is drawn, one update once one is, none after. Test: `aPageUpdateRemakesOnlyItsCopy`. | Done |
| G51 | Dec 15 Mac test: scrolled through the Apple ML page in Safari, then the toolbar button: the save carried the page at 45 KB ("toolbar, message"), the page with no drawn chart in it, though the same capture keeps 7 charts in WebKit and Chromium on that page. The Reader showed only the two diagrams that are image files. The capture paired each drawing with its place in the copy by its rank among all `svg, canvas` and gave up on any difference in their number; it now finds each in the copy by its path from the document's root (shadow trees skipped), so nothing else in the page (another extension's elements) can stop it. Every capture now reports what it found ("drawings: svg 115, nested 101, unframed 6, made 7 (348 KB, 17 ms)", or why none: out of time, too large, the error), and development builds log it with each save, highlight and page update. Drawings budget 400 → 700 KB (an 8th chart on that page was left out); the page stays within 1 MB. Checked on the real page in WebKit and Chromium (temporary CI job, since removed). | Done |
| G52 | Dec 15 Mac test through Share: the copy again had only the page's two picture files ("found 2 kept 2"), and the log had no line from the share sheet, because its notes were written to the console only when Laterwise came to the front, which a Mac share over Safari doesn't do. Debug builds now print them when the capture is taken in, and the share sheet's line says what became of the page's copy ("html 410 KB in 20 ms", or why none was sent: time used before the copy, a copy too slow, a page not copied, an error) and what was found of its drawn figures, as the toolbar's line does since G51. An error thrown while turning drawings into pictures is now recorded in that report (it was silently dropped) in both scripts. Diagnostics only: nothing changes in App Store builds beyond one short key in the share script's results. | Done |
| G53 | Dec 15 Mac test of G51/G52, after quitting Safari and installing the build: the toolbar save of the scrolled Apple ML page carried 459 KB with every chart ("svg 115, nested 101, unframed 6, made 8 (406 KB, 14 ms)"), and the copy kept all 10 pictures (8 charts, 2 diagrams), confirmed in the Reader. The earlier empty saves were Safari still running an older page script in an open tab. Share › Laterwise on the Mac still gave one figure: Safari's Share on the Mac hands over the link alone, so the copy is downloaded and has only the picture files. Recorded under §9 as part of the known limitation; nothing to change in 1.1.0. Testing note: with the TestFlight build and an Xcode build both installed, Safari lists two Laterwise extensions and may enable only one after a restart; keep one copy installed while testing. | Done |
| G54 | Pre-release review of G46–G53. One fix: a copy made from Safari's page recorded how many drawn figures it *kept*, while a later page from Safari is measured by how many it *carries*. Where the copy leaves a drawing out (outside the article, or over its size limit), every update from that page looked like more and remade the copy, up to the extension's six a page. The copy now records the figures its page carried, so a page replaces it only when it really has drawn more; a test checks the count. Checked and fine: the extension's scroll listener does nothing until the page was saved with its copy, and never more than six updates a page; a page update adds and resurfaces nothing and is dropped for a page not saved; the direct read and re-run of the page script are time-limited and their failures caught; drawn charts become pictures (no script runs in them) and the Reader still loads only local files; pictures are asked for with the page's site alone as referrer and retried once after 1.5 s when a site is busy; the template-note, `<object>` and figure-frame rules have tests from the real pages; diagnostics are debug-only. | Done |
| G55 | Dec 15 iPhone test (Xcode build): on an arXiv paper, the first highlight showed on its item but not in the Reader; a second one did. The log shows both saved, the copy made from arXiv in 11 s (now with its 10 figures) and no error, but not the words of the first highlight, so the cause isn't confirmed. One likely cause fixed: G48 left out every arXiv note with a role other than footnote, endnote or thanks, so a footnote's mark or text given apart (`ltx_role_footnotetext`), an affiliation and the like were dropped too, and a highlight across one couldn't be found in the copy. Now only print-layout notes are left out (shortheadings, firstpage, lastpage, running heads); a test keeps the others. Debug builds now log each highlight the Reader can't find in the copy, with its words and the words around them. Also reported: the extension off after Safari restarts following an Xcode install over the TestFlight build (a differently signed app replacing it), and a highlight not saved once (no failing log yet). | Done |
| G56 | Dec 15 Mac log (mac_1215_010): the first arXiv highlight still not in the Reader. The new log line gave its words: "p (m → ∞): rejecting NTK…". The "p" is arXiv's invisible spacing letter after a bold label (`<span style="visibility:hidden">p</span>`). The selection script, when the selection touches a formula, read text set invisible; the Reader's copy leaves it out, so the words never matched. Fixed in the shared script (Highlights.js, kept identical in content.js and PageCapture.js): (1) the selected words leave out invisible text, as Safari's own selection text does; (2) the page's letter index in Safari leaves it out too (checked only under an element whose own style names visibility, so pages pay almost nothing), so a selection across the spacer is found in Safari and in the Reader alike; (3) a highlight not found is looked for again with up to 3 letters off either end, keeping at least 16, so highlights already saved with the "p" are drawn; the Swift refinder (Refresh Copy) allows the same, so they aren't marked missing. Checked on the real page in a browser: old script saved "p (m → ∞)…" and the copy missed it; new script saves "(m → ∞)…", and both the new and the old words are found in the page and in the copy; a missing highlight costs about 1 ms more. Tests: the script run in JavaScriptCore (found with the "p", found without, short or 4-off words not guessed), the refinder (found, not missing). Removed the temporary page-fetch workflow. | Done, CI passed |
| G57 | Pre-submission review of G55–G56. Found: the Reader's `case "missing":` held only a `#if DEBUG` block, so a Release build (Archive) would have had an empty case, which Swift refuses; CI builds Debug only, so it passed. Added a `break` after the block. The other cases that start with an `#if` have an `#else` or a statement after it. Build raised to 15 (14 is on TestFlight). CI now also builds the package in Release (`swift build -c release`) and checks it for warnings, so code left out of App Store builds can't hide a compile error again. | Done |
| G58 | Found in the App Store preview. (1) arXiv's numbered lists showed each number twice ("1. 1."): arXiv writes the number into the item and turns the list's own off with `list-style-type:none`, a style the copy dropped. A list item with that style now keeps it as `lw-plain` (no marker); other lists keep their numbers. New copies only; existing ones show it after Refresh Copy. Test: `aListThatNumbersItsOwnItemsIsntNumberedTwice`. (2) Not fixed, for 1.2: in the Reader on iPhone, dragging a selection into a display formula can slide the whole page a few points sideways until the highlight's colour is chosen; it needs testing on a device. (1) ships in 1.1.1 (build 16), not 1.1.0: build 15 went to review without it. | Done, in 1.1.1 |
| G59 | Search read only the start of articles saved from Safari. An item keeps the page text Safari shares, its first 4,000 characters (menus included, about 500–600 words of article), so a word further down a long article didn't find it; links fetched by the app kept 20,000. The whole article was already on the device, in its reading copy. Now each copy's text (up to 400,000 characters, so a long paper or a short book whole; its title, byline, scripts and formulas' TeX source left out; figure captions and lists kept) goes into a new table on this device only (`copy_text`, migration `v9-copy-text`, no sync trigger), with its own FTS5 index and its Chinese and Japanese in pairs, as `search_terms` has. Search reads it alongside the item's own text and highlights, ranked and word by word. Written when a copy is made or refreshed; copies made before, and copies from iCloud (marked to be read again when their pack arrives), are read in the background after the search terms, a few at a time. A copy deleted in Settings keeps its text for search; deleting the item deletes it. The item's own `contentText` is unchanged, so the copy maker's completeness check and summaries work as before. Tests: `CopyTextTests` (found deep in a copy, by prefix, across title and copy, in Chinese; backfill once; limit; delete; trash), `CopyTextExtractionTests`, `CopyTextIndexTests`. Ships in 1.1.1, build 16. | Done, in 1.1.1 |
| G60 | Found testing 1.1.1 on a device. (1) **Later's own search didn't use the index:** the search field at the top of Later (and on the Mac above its list) filtered the rows by what they show (title, note, summary, site, description), so "PlainCNN" or "open source" from inside an article found nothing there, though the main Search found it. Later's search now also asks the index (items in Later, after a 250 ms pause in typing) and shows an item either way. (2) **30,000 characters missed most of a paper:** in arXiv 2612.13660v1 (74 pages, about 208,000 characters) "PlainCNN" first appears at about 101,000. A copy's text is now kept up to 400,000 characters, its Chinese and Japanese pairs up to 120,000; `CopyText.version` 2 makes every copy read before be read again in the background. (3) **arXiv's own bullets and numbers on a line of their own:** an item that writes its own "•" or "1." ahead of a paragraph (G58's `lw-plain`) showed the mark, then the words on the next line. The mark now goes into the paragraph's first line, as Safari shows it. New copies only; existing ones after Refresh Copy. (4) **Apple Intelligence "Not available on this device" on iOS 27.3 in China:** not changed in the app. Laterwise asks the system each time and shows what it answers, and the system answers that the device isn't eligible for apps' use of the on-device model; when Apple opens it, Laterwise uses it without an update. Tests: `aWordFarIntoALongPaperFindsIt`, `laterSearchFindsItsItemsByTheirCopy`, `copiesReadBeforeWholePapersAreReadAgain`, `anItemsOwnBulletStaysOnItsFirstLine`, and `aListThatNumbersItsOwnItemsIsntNumberedTwice` extended. |
| **F** | **Release** | | | |
| F1 | Move the "Work" release to 1.2 in `prd.md`, `product_strategy.md`, `ai_sessions_spec.md` | §8 | XS | Done |
| F2 | Privacy notes and App Privacy answers: the DOI sent to Crossref | §2.4 | XS | Done (Dec 10): App Review notes updated; the privacy page's Crossref line is live |
| F3 | Translations of new strings (ja, zh-Hans, zh-Hant, de, fr, es), checked by a native speaker | — | S | In progress |
| F4 | QA: paper platforms list, OCR set, migration, shopping fixes, the checks by eye for D3 and D4 | §6 | M | Not started |
| F5 | App Store: What's New, screenshots if the Compare or Screenshots screens appear in them | §7 | S | In progress: What's New drafted to what's built (Dec 11, with the Reader for papers and the Mac Reader window) |
| F6 | Submit 1.1.0 | §7 | — | Not started |

## 1. Scope at a glance

| # | Item | Kind | Free / Pro | Size |
|---|---|---|---|---|
| 1 | PDF metadata: subject, keywords, XMP, first-page fallbacks | Enhancement | Free | M |
| 2 | Paper platforms: more PDF links mapped to their article pages, DOI lookup | Enhancement | Free | M |
| 3 | Search: authors, keywords, venue and DOI searchable; Chinese and Japanese words found mid-sentence | Bug fix + enhancement | Free | M |
| 4 | Book scan text accuracy (reading order, all pages kept, hyphens, line placement) | Bug fixes | Free | M |
| 5 | Book scan: export the text as a reading PDF | Enhancement | Free | M |
| 6 | Screenshots search redesign (Photos-style) | Enhancement | Free | M |
| 7 | Review prompt at more good moments | Enhancement | — | S |
| 8 | Redeem Code (paywall and Settings) | Enhancement | — | S |
| 9 | Compare view polish | Polish | Pro (as today) | S–M |
| 10 | Price chart dates as short dates (Japanese "11/9", not 「11月9…」) | Bug fix | Pro (as today) | XS |
| 11 | Amazon: a variant chosen in the app keeps its own price | Bug fix | Free | S |
| 12 | Sephora app: each variant shared is its own product | Bug fix | Free | M |
| 13 | Shopify shops: pictures, and the chosen variant's price | Bug fix | Free | S–M |
| 14 | A product's variant shown; other shops' variant links | Enhancement + bug fix | Free | S–M |
| 15 | Back-in-stock alerts | New feature | Pro (price watch) | S |
| 16 | Watching widget (Home and Lock Screen, Mac desktop) | New feature | Pro (price watch) | S–M |
| 17 | Offline reading: reading copies, the Reader, highlights in it, updates | New feature | Free to read; Pro for automatic updates and iCloud copies | L |

S is up to 2 days, M is 3–5 days, L is about 3 weeks, XS is under half a day.

**Not in 1.1.0.** The PRD and the strategy doc call the AI-sessions "Work" release (S2–S7,
the Friday Recap R1, R3) "1.1". It moves to **1.2**, so 1.1.0 can ship in January with the
fixes above. The PRD, the strategy doc and the sessions spec now say 1.2, and the Work
release's follow-ups say 1.3.

**Planned for 1.2: price protection after purchase** (PRD M10). When a receipt or an order
confirmation saved to Laterwise matches a saved product, the product is marked bought, with
the price paid and the date. Its price watch carries on through the shop's price-adjustment
or return window (a default per shop, editable), and an alert says when the price drops
below what was paid: "Down $12 since you bought it. Best Buy adjusts prices for 15 days."
It reuses the receipt kind, the price watch and the alerts, and needs receipt matching and a
table of shops' windows.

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


### 2.6 As built (Dec 10)

**PDF details (A1, A2).** `PDFMetadata.details` (`FileMetadata.swift`) now reads the info
dictionary's Title, Author, Subject and Keywords, and the catalog's XMP packet
(`PDFXMP` in `PDFDetails.swift`; only packets up to 1 MB, parsed with external entities
off, prefixes resolved so `dc:` and `prism:` are found whatever a tool calls them).
`PDFDetails.combining` puts them together:
- **XMP first**, then the info dictionary: `dc:title` (its x-default), `dc:creator`,
  `dc:description`, `dc:subject` and `pdf:Keywords`, `prism:doi`/`pdfx:doi`/`crossmark:DOI`
  or a DOI in `dc:identifier`, `prism:publicationName`, `prism:coverDate` or
  `publicationDate`.
- **Subject:** a citation (under 200 characters, with a DOI, or a year and a comma or
  semicolon, and no sentence) gives the journal (what precedes its first comma or
  semicolon) and the DOI. Sentences are the abstract of a paper (one with a DOI or a
  journal), else the PDF's description.
- **Placeholders:** titles like "main.dvi", "Layout 1", "Untitled-3", a DOI or a
  manuscript number alone (one ASCII word with four or more digits; "COVID-19" stays);
  authors like "Administrator", "Microsoft Office User", "Owner". Author fields are
  split on ";", "and" and "&".
- **Dates:** for a PDF from the web, only the date the paper says it appeared (PRISM),
  never the file's creation date.
- **Keywords** are split on commas and semicolons, their label dropped ("Keywords:",
  "Index Terms—", "关键词："), each kept once, at most 20. A paper page's
  `citation_keywords` and `dc.subject` are kept too, never a story's.

**Paper pages and Crossref (A4, A5).** `PaperLink.publisherPage` maps about 20
publishers' PDF links to their pages (ACM, IEEE, Springer, Nature, Wiley, Taylor & Francis,
SAGE, ScienceDirect, PMC, PLOS, MDPI, Frontiers, SSRN, NeurIPS, PMLR, CVF, J-STAGE, OJS
journals). When a page turns the app away or lacks the authors or abstract, Crossref's
public API is asked by DOI (`Crossref.swift`), sending only the DOI. A DOI found in a
page's scripts or on a PDF's first page is used only when Crossref's title matches the
paper's (70% of its words), so a cited paper's DOI never names the item.

**Search (B1, B2).** A device-only table, `search_terms` (migration `v8-search-terms`),
holds per item:
- `facets`: authors, journal, DOI, publisher, abstract and keywords;
- `pairs`: Chinese and Japanese text as overlapping character pairs (成年人的依恋 is
  成年 年人 人的 的依 依恋), so 依恋 is found mid-sentence whatever the context.

It's outside `SyncCatalog`, so nothing new goes to iCloud and 1.0 devices are unaffected.
Triggers mark a row stale when its item's searched columns or highlights change; the
app refills stale rows in the background between passes (25 items a batch; a tenth as
many in Low Power Mode or when the device is hot, none when it's critically hot). Ranked full-text results come first; matches found only through the new
table follow. Word segmentation (NLTokenizer) was set aside: it splits by context, so a
two-character search and the same word in a sentence could come out differently.

**On the item (A6).** A paper's keywords show as chips under its abstract (or in a
Keywords section); each opens Search for it. Meaning-based search reads a paper's
authors, keywords and abstract too, for items embedded from now on.

**Publishers' readers (Dec 10).** ACM's eReader (`/doi/epdf/`), saved from Safari, came
with no authors or abstract: the page Safari showed was used as it was, and neither the
paper's page nor Crossref was asked. A paper's page Safari showed that names neither now
gets them from the paper's page, else Crossref by its DOI. Its offline copy is the paper's
PDF (ACM's `/doi/pdf/`, Wiley's `/doi/pdfdirect/`), else its full text as a page (ACM's
`/doi/fullHtml/`, the others' `/doi/full/`), never the viewer itself: a PDF.js text layer
is pieces of lines, drawn only for the pages scrolled to. Where the publisher turns the app
away from both, there's no copy and Read opens the reader in Safari.

**Not built: A3,** guessing a title, abstract or DOI from the first page's text. The
DOI on a first page is still used when Crossref's title matches; the rest waits for 1.2.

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

**Built (Dec 7): C1, C2 and C5.**

- **C1.** A scan now saves `1-pages.json` (`BookTranscript` in `Model`) beside its PDF:
  each page's printed number, its words as read best, and its lines with box and
  confidence, in reading order. The Ingestor files it in the `transcript` role (only
  when it comes with a PDF; a JSON file shared alone stays a file). The extractor takes
  the item's text from it, every page, with no cap, and doesn't read the PDF back. Scans
  saved before keep their text from the PDF.
- **C2.** `PagePictureReader.readingOrder` finds a gutter: lines on both sides, few
  across it, and a right column that starts at a margin. It reads column by column, a
  line across the columns (a title, a foot) staying where it falls, and looks again
  inside each column, so a spread of two-column pages works too. Lines on one row read
  left to right. Book pages use it; price tags keep their top-to-bottom order.
- **C5.** Roman page numbers: small letters at the head or foot ("xii", "— iv —",
  "p. ix", "xv  INTRODUCTION"), capitals at the foot only, since at the head they're
  usually a chapter's number. Live Text gets the PRD P6 languages (Korean, Italian and
  Portuguese added). The scan sheet shows "Scan one page at a time, pressed flat",
  translated.

**Built (Dec 7): C3 and C4.**

- **C3.** `PageTextPlacement` (in `Extraction`) matches the two readings character by
  character (a diff of their letters, spaces left out), not line by line. Each line of
  Live Text's words is cut where its characters pass from one printed line to the next,
  and each piece gets that line's box, or the part of it its characters cover, so two
  pieces read off one printed line sit side by side. A few characters matched by chance
  out of sequence (a paragraph's "Th" to the "TH" of a running head Live Text left out)
  go with their neighbours. Where the readings hardly agree (under 40% of characters),
  the PDF gets the document reader's own lines, which are in the right places. The PDF's
  text layer no longer spreads lines evenly down the page.
- **C4.** `PageTextLayout` (in `Extraction`) turns a scan's transcript into the item's
  text. It joins lines into paragraphs: a paragraph ends on a short line that ends a
  sentence, at a short heading, or before a list item, and runs on over a page's turn.
  A page Live Text read in paragraphs keeps them. A word split by a hyphen is made whole
  when the device's spelling dictionary, in the text's language, knows the joined word
  (`UITextChecker` or `NSSpellChecker`); otherwise it keeps its hyphen ("well-known",
  "four-mile"). Chinese and Japanese lines join without a space. A running head repeated
  on two pages or more, and the page's number (alone, or with its head), are left out.
- Both are pure Swift and tested in CI.

**Measuring it.** Build a set of 30 page photos with their true text:

- English, Simplified Chinese, Japanese (horizontal and vertical 縦書き)
- two columns, footnotes, a curved page near the spine

Vision's readers and Live Text both run on macOS, so a test on the CI runner can compute
the **character error rate** and fail if it rises. Targets:

- 1% or less for clean English pages
- 2% or less for Chinese and Japanese horizontal text

Vertical Japanese is measured but has no target in 1.1.0: test it on a device first.

**Built (Dec 7): C6.** `OCRRegressionTests` (ExtractionTests/OCR) makes 30 pages on the
CI Mac with Core Text and Core Image rather than photographing books, so no book is copied
and the pages are the same on every run. The text is our own. The set:

- 12 English, 9 Simplified Chinese, 6 Japanese set across, 3 Japanese set vertically
- one column, two columns, footnotes; each with a running head and a page number
- clean, tilted 1.6°, soft (blurred, grainy, low-quality JPEG), shaded, curved near the
  spine

Each page is read as a scan's page is (`PagePictureReader.lines(picture:inColumns: true)`,
so reading order counts), and its character error rate is measured against the text set
on it. Case, spacing and characters that print alike don't count. Targets: 1% for clean
English, 2% for clean Chinese and Japanese. Worn pages have looser ceilings that catch a
reading getting worse. Vertical Japanese is measured and printed, with no target. Real
photos (curl, glare, a thumb) still need a device test.

First measurements (CI, Dec 7):

| Pages | Characters wrong |
|---|---|
| English, every layout and wear | 0–0.44% |
| Chinese, clean / tilted / soft / shaded | 0–0.88% |
| Chinese, curved near the spine | 4.41% |
| Chinese, two columns and footnotes | 0–1.21% |
| Japanese set across, every layout and wear | 0–0.76% |
| Japanese set vertically | about 80% (Vision doesn't read vertical lines) |

The set found two reading-order faults, both fixed: a chapter's last column of two or three
lines was read across the page, and on a tilted page the foot of the left column, leaning
past where the right column starts, was read as a line across both. Vertical Japanese needs
its own reading before it can have a target (1.2).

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
- **Built (Dec 7).** `PageTextLayout.layout(of:)` now gives paragraphs, headings and
  where each book page begins (`LaidOutText`). `ReadingPDF` (Core Text, A5) sets the
  title block, the note box, headings, "p. 43" markers in the outer margin, one bookmark
  per book page (PDFKit outline), the running head from page 2, "n / total" footers, and
  highlights, marked and listed with their pages. `ReadingMarkdown` writes `# Book`,
  `*Author*`, the note as a quote, `##` headings, "[p. 43]" where pages begin, and the
  highlights. The book's author is now kept in the scan's reading, from the ISBN lookup.
  Copy Text, Export Text as PDF… and Export as Markdown… are in "Text on the Pages"; the
  two exports are also in the scan's Share menu. All Free.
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

**Built (Dec 7).** All five count as successes through `ReviewMoment`, which the root view
watches. "Decide in Compare" is marking the group done (Mark as Done…), as Compare has no
separate Decide action. The 10th save is counted once, from the saves ingested.

**Never ask:**

- on first launch (the 3-day rule already ensures this)
- in the middle of a capture or a purchase

The system also limits the prompt to three times a year.

### 5.2 Redeem Code

**Dropped (Dec 10).** The button, hidden since Dec 7, is removed from the code and its string
from the catalog. Offer codes still work without it: from a code's redemption link, or the
App Store app's own Redeem, arriving through `Transaction.updates`.

- **Where.** In the paywall footer, next to Restore Purchases, and in Settings › Laterwise
  Pro: **Redeem Code**.
- **How.** It opens Apple's sheet with `.offerCodeRedemption(isPresented:)` (iOS and macOS).
  On completion, `ProAccess` refreshes from `Transaction.updates`.
- **Codes.** Create them in App Store Connect: one-time codes for press and reviewers,
  custom codes for campaigns.
- **Check first.** Confirm in App Store Connect that the lifetime purchase can take offer
  codes too, not only the subscriptions.
- **Built (Dec 7).** `RedeemCodeButton`, in the paywall (beside Restore Purchases, with
  Terms and Privacy on a second row) and in Settings (also for subscribers, not for Pro
  for life).
- **Hidden until there are codes (Dec 7).** StoreKit can't tell an app whether any offer
  codes are set up, and with none the sheet can only say "no configured offer code". So
  the button is behind one switch, `RedeemCodeButton.isOffered`, now off. Codes still work
  without it: from the redemption link App Store Connect makes for each code, or in the
  App Store app (account › Redeem Gift Card or Code), and arrive through
  `Transaction.updates`. Turn the switch on in the first release after the first codes
  are made.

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

### 5.6 Amazon: a variant chosen in the app keeps its own price

**Seen.** The person chooses a variant in the Amazon app and shares it:
- The default product is https://a.co/d/0digls15, Style: Berry.
- The chosen variant is https://a.co/d/0by9psUg, Style: Acai Mango + Lip Topper Duo.

Laterwise shows the chosen variant's picture, but Berry's price.

**Why (from the code; to confirm on a device).**
- The app shares only a short link. Laterwise follows it to the chosen variant's page
  (`/dp/<its ASIN>`), whose picture is right.
- Amazon's page names its main variant as the canonical link of every variant. When a short
  link is resolved, `ItemRepository.applyExtraction` replaces the item's link with that
  canonical link, which is Berry's.
- The rule that keeps the chosen ASIN (`ItemRecord.canonicalLink`) is used for Safari saves,
  but not here. From then on, price checks read Berry's page.
- A second possible cause, if the first price is already wrong: the price is read from the
  page's list of styles, whose first entry is Berry's, rather than from the chosen variant's
  price.

**Fix.**
- Carry the address the short link ended at in `Extraction`.
- When Amazon's canonical link names another ASIN, keep the one reached
  (`canonicalLink`).
- Read the price from the chosen variant's price block, not from the first price on the
  page.

**Check.**
- On a device, save both links with the development log on (it prints the price found and
  where), and see two items with two prices.
- Unit test: a short link resolved to a variant's page, with the main variant as canonical,
  keeps the variant's ASIN.

### 5.7 Sephora app: each variant shared is its own product

**Seen.** Sephora's app shares the same link for every variant. Only the text names the
shade, and the picture is the shade's:

> Check out this product at Sephora.com - LANEIGE Lip Sleeping Mask – Intense Hydration Lip
> Treatment with Vitamin C - **Berry** + picture + https://www.sephora.com/product/lip-sleeping-mask-P420652
>
> … - **Strawberry Shortcake** + picture + (the same link)

Saving the second shade says the product was added already. sephora.com doesn't have this
problem, because each variant's link has its `skuId`.

**Why.**
- A second save of a link that names one product refreshes the item already saved
  (`Ingestor.refreshProduct`, `bringBack`), unless the two names name different variants.
- `ProductMatching.variantsDiffer` knows storage sizes, screen sizes and colour words. It
  doesn't know shade names like "Berry" or "Strawberry Shortcake", so the two shares look like
  one product.

**Fix, in two steps:**

1. **Tell variants apart by the shared name.**
   - When two shared names are the same up to their last " - " part, and that part differs
     ("Berry", "Strawberry Shortcake"), they're two variants, so the second becomes a new
     item.
   - Sharing Strawberry Shortcake again refreshes the Strawberry Shortcake item.
   - This keeps the shared picture as the item's.
   - It works for any shop whose app shares one link for every variant.
2. **Give each variant its own link.**
   - Sephora's product page lists every SKU with its variant name and `skuId`.
   - Find the SKU named in the share and save the item as `…-P420652?skuId=…`, the link a
     save from sephora.com gets.
   - The variant's price, picture and price checks are then its own, and a save of the same
     shade from the app and from the website are one item.
   - Sephora's page is read in the built-in browser renderer, because it turns plain fetches
     away.
   - If the SKU isn't found, step 1 still keeps the shades apart. Price checks then read the
     product's default price, which is the same for most shades.

**Check.**
- Unit tests: two Sephora shares differing only in shade make two items, and the same shade
  twice makes one.
- On a device: Berry, then Strawberry Shortcake, from the app, then Strawberry Shortcake from
  sephora.com. Expect two items, each with its own `skuId` link.

### 5.8 Shopify shops: pictures, and the chosen variant's price

**Seen.** Products saved from https://us.laneige.com/products/lip-sleeping-mask-topper?variant=50569510748212
and https://soldejaneiro.com/products/cheirosa-62-hair-body-fragrance-mist show no picture.

**Why (from the code; to confirm on a device).**
- Both shops run on Shopify. Shopify's themes write the page's `og:image` as a plain
  `http://` address, with an `https://` copy in `og:image:secure_url`.
- Laterwise takes `og:image` first (`HTMLParser`). iOS's App Transport Security refuses
  plain-http picture loads, and the app has no exception, so nothing shows.
- A related problem: `?variant=` picks a variant, but the page's schema.org data lists every
  variant's offer, and Laterwise takes the first, which is the default variant's price.

**Fix.**
- Prefer `og:image:secure_url`, and load any `http://` picture address as `https://`.
- For a Shopify shop (its pictures under `/cdn/shop/` or `cdn.shopify.com`), read the
  product's own data at `/products/<handle>.js`. It holds every variant's id, price, picture
  and availability, so the one in `?variant=` gives the right price and picture.
- If a shop turns plain fetches away, the built-in browser renderer reads the page, as for
  other shops.

**Check.**
- Unit tests: a Shopify page with an `http://` `og:image` gives an `https://` picture, and a
  `?variant=` link takes that variant's price and picture from the `.js` data.
- On a device: both links, and the Sol de Janeiro page if it's served only to browsers.

### 5.9 Status of the shopping fixes: built

All three are built, with unit tests, and wait for the checks on a device.

- **E1, Amazon.**
  - When Amazon's canonical link names another ASIN than the page reached, the page's
    address is kept, in the extractor (`ShopLink.namesAnotherVariant`) and for Safari
    saves (`ItemRecord.canonicalLink`). A short link now becomes the chosen variant's
    link, and its price checks read that variant.
  - Items saved before the fix keep the main variant's link: save the variant again.
- **E2, Sephora app.**
  - Step 1: two shares of one link whose names differ only in their last " - " part
    (`SharedText.variantPart`, `ProductMatching.sharedVariantsDiffer`) are two items, in
    both save-again paths (`refreshProduct`, `bringBack`). A part that's a price or a
    discount ("- $79.99", "- 20% off") isn't a variant, so a price drop still refreshes.
  - Step 2: when the page can be read, its own data (`linkStore`) gives the shade's
    `skuId`, price and main picture (`ShopVariant`). The item's link becomes
    `…?skuId=…`, its name gets the shade, and the price is the shade's.
  - Not yet: finding the `skuId` in the built-in browser's page, for when Sephora turns a
    plain fetch away. Step 1 still keeps the shades apart then.
- **E3, Shopify.**
  - `og:image:secure_url` is preferred, and every picture address is made https
    (`PageText.secureImage`) where it's read, stored and shown. Items saved before the fix
    show their pictures too.
  - The chosen variant comes from the page's schema.org data rather than
    `/products/<handle>.js`, so price checks need no second request. It's picked by the
    link's `?variant=`, from a `ProductGroup`'s `hasVariant` or from each variant's
    offer. A Shopify link keeps its `?variant=` as the item's link.

**Device test, Dec 6, and the fixes after it (built):**
- **Sephora app:** the app sends its words ("… - Berry") beside its link, and the share
  extension dropped them, so step 1 never saw a shade. The item's words are now kept when no
  text attachment gave any, and a plain-text item is read however the app gives it.
  Sephora's bot protection also turns the built-in browser away ("Access Denied"). That was
  taken for a sign-in, and it isn't one any more. So step 2 (`skuId`) works only when a plain
  fetch is let through.
- **LANEIGE US (from Safari):** after another shade is picked, a Shopify page's address
  says `?variant=…`, but its data and pictures stay the shade it was opened at, which is
  what Safari read. The variant now comes from the product's own data
  (`/products/<handle>.js`: price in cents, name, picture, stock), when saving and in
  price checks (`ShopifyProduct`).
- **Amazon (a.co/d/01KOImPU):** the built-in browser now opens a variant's page with the
  variant selected (`psc=1`), and a price range ("$24.00 - $36.00") is no longer taken as
  the price. Development builds now log the price read, its source and the page's path, so
  the next log shows which price was found where.

**Checks on a device:**
- **Amazon:** the two a.co links from §5.6 make two items, each with its own price.
- **Sephora app:** share Berry, then Strawberry Shortcake, then Strawberry Shortcake
  again. Expect two items, and a refresh the third time.
- **Shopify:** both links from §5.8 show their picture. LANEIGE's `?variant=` link shows
  that variant's price.

### 5.10 A product's variant, and other shops' variant links

**Asked (Dec 6).** When a product saved from a shop's site or app has a variant (a style,
size, colour or shade), show it, if Laterwise can read it. And review the code so the
Amazon problem (the main variant's price for the variant chosen) can't happen at other
shops.

**Variant shown (E4).** A new `ProductFields.variant` holds the values the shop shows for
each choice, in its own words, such as "Berry" or "Black · M" (`ProductVariant`). Values
only, without the shop's labels ("Shade:", "Size:"), so it reads the same in every
language. It's read from:
- Shopify's product data (`/products/<handle>.js`): the variant's options. "Default
  Title" means the product has no variants.
- schema.org on the page: the chosen variant's `color`, `size`, `pattern` and `material`
  (from a `ProductGroup`'s `hasVariant`, or the product itself).
- Amazon's page: the selected value of each choice ("Style", "Size", "Color") beside the
  price (`AmazonVariant`), in a fetched page, in the built-in browser, and in Safari and
  share-sheet saves (`laterwiseShownVariant`).
- Sephora's own data: the SKU's `variationValue` and `size` ("Berry · 0.7 oz/ 20 g").
- A shop app's shared words, when the share names the variant after " - " (Sephora's
  app only), if nothing above gave one.

It's shown first in a product's row (where its name doesn't say it already), as a
"Variant" row in its details, and first in its Compare row, so two shades of one product
read apart. Two saves of one link whose variants differ are two items. The person can edit
it in the product's correction sheet, and an edit is kept (PRD U5). A variant read once is
kept if a later read of the page names none.

**Other shops (E5).** The same problem can come from three places:
1. *The canonical link names the main variant.* `ShopLink.namesAnotherVariant` now knows
   the variant parameters of more shops: Target's `preselect`, eBay's `var`, Zara's `v1`,
   Ulta's `sku`, Wayfair's `piid`, Gap's `vid`, Macy's `swatchColor`, Lululemon's `sz`,
   and the generic `color` and `size`. The chosen variant's address is kept as the item's
   link, so price checks read that variant, and each variant's link is its own product
   (`ProductURL.key`), so saving another variant doesn't refresh the first.
2. *The page lists every variant's price.* schema.org data with several offers is read
   for the offer whose link or SKU names the chosen variant (§5.8), at any shop. A price
   range ("$24 – $36") is never taken as the price (§5.9), in the built-in browser and in
   Safari.
3. *Safari read the page before another variant was picked.* Many shops change the
   address but not the page's data when a variant is picked. When the address names a
   variant that the page's data doesn't (`SchemaOrg.missesVariant`), Laterwise reads the
   address afresh and takes its price, picture and variant if that data names it; if the
   shop turns the request away, the price the page showed on screen is kept, marked as
   shown. Shopify is read from its product data instead (§5.9).

### 5.11 Back-in-stock alerts

**Why.** A saved product that's sold out is the moment people most often forget about.
Telling them when it's back, in their size or shade, is something read-later apps and most
price trackers don't do.

**What.**
- A watched product that's out of stock (schema.org `OutOfStock`, Shopify's
  `available: false`, or the page's own words) shows "Sold out" on its row and in its
  details, and its price watch carries on.
- When a check finds it in stock again, an alert says so: "Back in stock: LANEIGE Lip
  Sleeping Mask, Berry". It counts toward the daily notification budget (PRD M5), like a
  price drop.
- It works per variant: it's the saved variant's stock that's read (§5.10).
- Pro, as part of the price watch. The "Sold out" label is Free.

**Built from.** The price checks (`PriceChecker`), the availability already read, and
the price-drop alerts (`UserNotificationScheduler.notifyPriceDrop`). New: the
availability recorded on each check, and the out-of-stock → in-stock change.

**Check.** Unit tests for the change found between two checks; on a device, a Shopify
variant that's sold out.

**Built (Dec 7).** Each check reads the stock as well as the price: a Shopify variant's
`available`, the page's schema.org offer (the saved variant's) or `product:availability`
tag, or, from the page as a browser shows it, its structured data (sold out only if every
offer is, unless the address names the variant) or Amazon's `#outOfStock` and Add to Cart.
A sold-out page that hides its price still records the stock. `ProductFields.stock` reads
schema.org's, Open Graph's and Shopify's words; pre-order and back order count as in stock.
"Sold Out" shows on the row (in place of the change) and in the details. A check that finds
a sold-out product in stock again sets `restockedAt` and, with Pro, sends "Back in stock:
name, variant" with the price. Not read from free text: a page's words for other sizes
would mislead. Back-in-stock alerts go out at once, like price drops, outside the Moments
budget.

### 5.12 Watching widget

**What.** A widget for the Home Screen, the Lock Screen and the Mac desktop that lists the
watched products: picture, name, variant, current price, and the change since saved, with
the target price when there's one. A product at or below its target, or back in stock, is
shown first. Tapping one opens it. Sizes: small (one product), medium (three), large
(six), and the Lock Screen's rectangular (one) and inline ("2 price drops").

**How.** Widgets never open the database (an extension rule), so the app writes a small
snapshot of the watched products to the App Group after each check, with their pictures
made small, and asks WidgetKit to reload. Pro, as the price watch is; without Pro, the
widget offers to unlock it.

**Check.** Previews for each size, in light and dark, with long names in Japanese and
German; on a device, a price drop shown on the Lock Screen after a check.

**Built (Dec 7).** `WatchingSnapshot` (Model) in the App Group, written by
`WatchingWidgetFeed` after every price check, by hand or on schedule, and at launch: the
12 most recently changed watched products, prices as the app writes them, pictures made
180 pixels in `WatchingPictures/`, made again only when the picture changes and taken
away when the product goes. WidgetKit reloads only when the snapshot changed. The widget
(`WatchingWidget`, beside Next Actions) orders news (under target, back in stock for a
week) first, then drops. Small: one product, picture, price, status, "+n". Medium: three
rows; large: six; each row opens its item (`nextmark://item/<id>`). Lock Screen
rectangular: the first product; inline: "2 price drops" or "No Price Drops" (iOS only;
macOS has no Lock Screen widgets). Without Pro it says "Watch Prices with Pro" and opens
the paywall. Previews: small, large with Japanese and German names, not Pro.

### 5.13 Offline reading (agreed Dec 7)

**Asked.** Read saved articles with no connection (on a train, the subway, a plane). Should
the copy be archived or compressed? Should it open in the in-app browser or Safari, and in
a reader by default? Can highlights be shown, jumped to and added offline, and appear in
Safari once online? When the page changes, are highlights kept, and should copies be
updated daily, monthly or never?

**Today.** An item keeps the page's readable text (`ReadableText`, cut at 20,000
characters) for search and AI, not for reading. Opening an item opens the page online in
Safari. The `archive` attachment role exists but nothing makes one yet (PRD P3). Highlights
are stored as text quotes (exact words with the words before and after), and Safari finds
them again by their words, not by where they were (`findHighlight` in `content.js`).

#### Advice

**1. Archive or compress? Keep a reading copy, not a web archive.**
- **Not a `.webarchive` or a full page.** It keeps the page's scripts, ads, trackers,
  fonts and consent banners. Many pages show nothing without their scripts, which can't
  run offline, and it's often 5–20 MB an article.
- **A reading copy instead:** the article alone (title, byline, date, text, its pictures),
  as clean HTML with no scripts, iframes, forms or trackers. Pictures are made at most
  1,600 pixels on the long side and stored as JPEG or HEIC. That's typically 0.2–2 MB an
  article, and it reflows on any screen.
- **Compression:** pictures are already compressed, and they're most of the size. The text
  is small. So on the device the copy is kept unpacked, as files in the item's folder, to
  open at once. Only for iCloud is it packed into one compressed file (Apple Archive,
  LZFSE), so it travels as one asset.
- **Signed-in pages:** saved from Safari, the copy comes from the page as the person saw it
  (signed in, past the consent banner), as Safari saves already read its words today. The
  copy is capped at about 2 MB of text. Saved from elsewhere, the app fetches the page.

**2. Where it opens: a Reader of Laterwise's own, by default, online or offline.**
- **Not Safari.** Safari can't open the app's files, and the in-app browser (Safari's view)
  can't either. Neither works with no connection, and Laterwise couldn't add highlights
  there.
- **The Reader:** a web view showing only the local copy, with every network load blocked.
  It has:
  - a choice of font, text size, theme (light, sepia, dark, following the system) and line width
  - the place reached remembered, and the reading progress shown
  - a toolbar with Open Original (Safari, or the in-app browser), Share, Highlights, and
    when the copy was made
- **Reader by default for articles, online too.** It's faster, the same everywhere, works
  offline, and is where highlights are added. Settings › Reading › Open Articles In:
  **Reader** (default) or **Safari**, for people who want the page itself. Products,
  videos, places and shops open as they do today.

**3. Highlights in the Reader: yes, all three.**
- **Shown:** the item's highlights are drawn on the copy by the same words-and-context
  matching Safari uses. The script is shared with `content.js` and kept identical by a
  test, as the price script is.
- **Jumped to:** Open at Highlight and the Highlights list open the Reader scrolled to it.
  Offline, that's the copy; online, the setting decides.
- **Added:** select words for the same colour bar and note as in Safari. The highlight is
  saved to the item with its page's address and text fragment, exactly as one saved in
  Safari. Highlights made offline sync to the other devices once the device is online, as
  everything does (PRD P1).
- **In Safari:** once online, Safari draws them on the page like any other. Drawing on the
  page is Pro today (Docs/highlights.md), and Free's 3 highlights per page still apply.

**4. When the page changes: keep every highlight, and update copies sparingly.**
- **Highlights are never deleted.** After an update, each is found again, in this order:
  1. its exact words with the same words around them
  2. its exact words alone, where they appear once
  3. close words (90% alike), marked as moved

  One that isn't found stays with its words, marked "No longer on the page". The Reader
  then says what changed: "Updated Dec 7 · 1 highlight no longer on the page".
- **How often: Weekly, Monthly (the default) or Never, not Daily.** Most articles never
  change after a few days, and daily updates of a library of hundreds would cost battery
  and data for nothing. Each update:
  - asks the site whether the page changed (ETag, Last-Modified, or the page's
    `dateModified`) before reading it again
  - replaces the copy only if the new one is a real article: not a sign-in, paywall,
    consent or error page, and not much shorter
  - runs on Wi-Fi, in the background, while charging, and only for items opened or saved
    in the last 6 months
- **By hand:** Refresh Copy on any item, whatever the setting.
- **The setting (Pro):** Settings › Reading › Update Saved Copies: Weekly, Monthly (default), Never.

**Decided (Dec 7):** all of it in 1.1.0; reading is Free; Monthly is the default update.
- **Free:** reading copies, the Reader, reading offline, highlights in the Reader (with
  Free's limits), and Refresh Copy by hand.
- **Pro:** automatic updates (Update Saved Copies: Weekly, Monthly, Never), and copies kept
  in iCloud, so a page that disappears from the web is still on every device. Without Pro,
  the setting shows Never, with what Pro adds.
- PRD P3 and P4 say so.

#### Jobs

- **O1 Reading copy.**
  - Made in the Extract stage for articles, by a reader extraction of the article's own
    elements (not `ReadableText`'s plain lines).
  - Kept in `Items/<id>/reader/` as `index.html`, `images/` and `copy.json` (source
    address, made-at, ETag, word count), recorded as an `archive` attachment.
  - Pictures fetched and made smaller; at most 15 MB an article; no video.
  - From Safari's page when saved there.
- **O2 Reader.**
  - A `WKWebView` with a content rule list that blocks all network loads, on iOS, iPadOS
    and macOS.
  - Type, theme, width and place kept; progress; the toolbar above.
  - Dynamic Type and VoiceOver.
- **O3 Opening.**
  - Articles open in the Reader; the setting picks Safari instead.
  - "Available offline" on the item's row and details.
  - Copies made in the background, on Wi-Fi, for articles saved before 1.1.0.
- **O4 Highlights.**
  - Shown, jumped to, and added with colours and a note.
  - Saved as `.web` anchors, so Safari shows them.
- **O5 Updates.**
  - The setting and Refresh Copy.
  - Change checks, validation, and the background task.
- **O6 Re-anchoring.**
  - The three-step search above; "No longer on the page" for the rest; the change summary.
- **O7 Storage.**
  - Settings › Reading shows the copies' size, with Remove Offline Copies and Download on
    Cellular (off by default).
  - iCloud copies follow the archive rule in `architecture.md` (Pro, with Sync Original
    Files on).

**Built (Dec 8): O1 and O2.**
- **O1.** `ReaderHTML` (Extraction) builds a forgiving HTML tree and takes away scripts,
  styles, frames, forms, the page's navigation, and what's hidden or named like comments,
  sharing, ads or cookie banners. The article is the element the page names for its body
  (`itemprop="articleBody"`, `entry-content`…), else the one whose paragraphs hold the
  most text, Readability's way (Chinese and Japanese characters count three times). It
  keeps only an allowlist of elements and attributes: links absolute and only to the web,
  a lazy-loaded picture's real address, no tracking pixels or SVG. A copy needs about 500
  characters (about 170 Chinese or Japanese ones); a sign-in, paywall or error page, or a
  list of links, gets none. `ReadingCopyMaker` (Pipeline) writes `reader/index.html`,
  `images/` (at most 1,600 pixels, JPEG, or PNG where see-through; a small JPEG or PNG as
  it came; 60 pictures and 15 MB at most) and `copy.json` (address, date, ETag,
  Last-Modified, words, size), made beside the old copy and swapped in. It runs in a new
  `readingCopy` stage after Extract, for links that aren't products, videos, places,
  shows or trips, nor on a video, map or social site. From Safari (the extension, and the
  share sheet's page script) the page comes as the person saw it: its HTML without
  scripts, up to 2 MB, kept beside the envelope as `page.html` (older versions leave it
  be), moved into the item's folder, and deleted once used; else the page is fetched. The
  copy is an `archive` attachment kept on the device (`syncPolicy = never`).
  `architecture.md` §5 and §12 say so: the copy's pictures are the one new kind of
  request, which the privacy notes (F2) mention.
- **O2.** `ReaderView` (Features) on iPhone, iPad and Mac: a `WKWebView` with a content
  rule list blocking every load but the copy's own files, page scripts off, a
  non-persistent store; links open in the browser. Its own script (in the app's script
  world) applies the font (System, Serif, Rounded), text size (8 steps, following Dynamic
  Type), theme (Automatic, Light, Sepia, Dark) and line width (Narrow, Medium, Wide),
  keeps the place reached per article and shows progress. Toolbar: Done, Appearance,
  Share, Open Original (**Open Page**, in words, since G6); the subtitle says when the copy was made. Opened with **Open in
  Reader** in the item's details where a copy is on this device (O3 makes it the default).
  Highlights in it come with O4.

**Built (Dec 8): O3 and O4.**
- **O3.** (Defaults and buttons changed by G1 and G3, §5.14.) Settings › Reading ›
  **Open Articles In**: Reader (the default) or Safari
  (`ArticleOpening`). Where a copy is on this device, the item's first button is **Open in
  Reader** (or **Open at Highlight** with one highlight, the Reader scrolled to it) and the
  page's link becomes **Open Page**; set to Safari, the page comes first and the Reader
  second. Offline (`ConnectionStatus`, a path monitor) the copy opens either way. A
  highlight's **Open at Highlight** follows the same rule. Rows and details say
  **Available Offline** (`arrow.down.circle`), and a row's context menu has **Open in
  Reader**. Copies for articles saved before 1.1.0, or on another device (the files don't
  sync): `PipelineRunner.requeueMissingReadingCopies` queues up to 25 at a time, newest
  first, whenever the network becomes Wi-Fi or wired (not expensive, not Low Data Mode),
  from launch too. A page that gives no copy, or fails its tries, is recorded in
  `modelSkip` (`readingCopy`) and not tried again until the OS changes.
- **O4.** The finding and drawing of highlights moved out of `content.js`'s closure into a
  block shared with the Reader, `Extensions/Shared/Highlights.js` (bundled in both apps);
  `ProductPriceTests` checks the two stay identical. The Reader draws the item's
  highlights in their colours (redrawn as they change, on any device), opens scrolled to
  one when asked, and lists them (Highlights in the toolbar: tap one to jump to it).
  Selecting words shows a bar under the article: the five colours (Pro) or Highlight
  (Free), and Add Note…. A highlight saved there is a capture envelope like Safari's
  (`.web` anchor with its words and context, the page's address), so it goes through the
  same ingest and Free's limit (3 per page together, a 4th kept as its own item with Pro
  offered in a banner), and Safari shows it on the page. It's drawn at once with the
  envelope's ID, which the highlight keeps. Tapping one offers Add/Edit Note…, Copy and
  Delete Highlight.

**Built (Dec 8): O5, O6 and O7.**
- **O5.** Settings › Reading › **Update Saved Copies**: Weekly, Monthly (the default) or
  Never; without Pro it shows Never, and choosing another offers Pro (a new paywall line,
  "Saved articles kept current"). `PipelineRunner.queueCopyUpdates` queues, 25 at a time,
  the copies last checked longer ago than that, of articles saved or opened in the last
  6 months. The app asks at most every 6 hours, and only on Wi-Fi (or wired) while
  charging: when it comes to the front, when Wi-Fi comes back, every 3 hours while open,
  and on iPhone and iPad in a background processing task that needs power and a network
  (`CopyUpdateTask`, `com.veloworkspaces.nextmark.copies`). Each update asks the site
  first with the copy's `ETag` and `Last-Modified` (a 304 costs nothing), then compares
  the article's words with the copy's (`textDigest`, SHA-256). A new copy is made only
  for a real article at least 70% as long as the copy; a sign-in, paywall or error page
  leaves the copy as it is. **Refresh Copy** (or **Make Offline Copy**) in the item's
  toolbar does it at once, whatever the setting or the network, and says what happened.
- **O6.** `HighlightRefinder` (Model) finds each highlight in the new article's letters,
  as the page script does: its words with the same words around, else its words where
  they appear once, else close words (90% alike, by edit distance around where a piece of
  them still is), marked as moved; the rest are "No longer on the page". Placements live
  in the copy's `copy.json`, never on the highlight, which keeps its words and note. The
  Reader draws moved highlights where they were found and leaves out missing ones; its
  subtitle says "Updated Dec 7 · Highlights no longer on the page: 1"; the item's cards and
  the Reader's list mark them, and a missing one doesn't open at its place.
- **O7.** Settings › Reading shows **Offline Copies** (their size, copies and packs) and
  **Remove Offline Copies…**, which removes them from this device only (highlights and
  notes stay); older articles then aren't copied again by themselves, but a new save or
  Refresh Copy makes one. **Download on Cellular** (off by default; on since G3): on cellular a copy's
  job waits an hour without using up its tries, and runs as soon as Wi-Fi is back. With
  Pro and Sync Original Files on, each copy is also packed (`ReadingCopyPack`: its files
  one after another, LZFSE-compressed, an own small format rather than Apple Archive, so
  it unpacks only the copy's own files) as `reader.pack`, an `archive` attachment with
  `syncPolicy = ifEnabled`; a device it reaches unpacks it where its own copy is older.
  `architecture.md` §4 and §5 say so.

**Check.**
- Unit tests:
  - the copy's clean-up: scripts, iframes and trackers removed; pictures made smaller
  - re-anchoring: exact, alone, close, and gone
  - update validation: a paywall, a 404 and a much shorter page are refused
- On a device, in Airplane Mode:
  - open five saved articles (news, a blog, a Japanese and a Chinese site, one behind a
    sign-in saved from Safari), add highlights, then go online and see them in Safari on
    the Mac
- A page edited by hand on a test site: its highlights are found again or marked.

**Size and timing.** About 3 weeks of work (L), all in 1.1.0: the submission moves from
Jan 18 to about Feb 8 (§7).

### 5.14 Dec 8 device test: the item screen, Pin, copies, times

From the Dec 8 test on an iPhone (an arXiv paper, articles saved without highlights).

**G1. The item screen, as Mail and Notes show a message.** The title is no longer in the
bar (the header shows it, large). The row of buttons under the description (Open in
Reader, Open Page or Open at Highlight, View PDF, Share, of three sizes) is gone; the
bottom bar has **Share** and **Pin** at its leading end and **Open** at its trailing end,
alike. Open goes to the page in the browser online and to the copy in the Reader
offline (or always to the copy, set to Reader); a saved file (a PDF, a photo) opens
itself in Quick Look. Held (on the Mac, its arrow), Open lists the other ways: Open Page,
Open in Reader, View PDF. On the Mac the three are in the window's bar. A highlight's
card, tapped, opens the page at it: online in the browser (its text fragment, every
highlight marked), offline in the Reader at it; its menu keeps Open at Highlight, Copy,
Note, Color and Delete. The share sheets and the Reader are presented from the list, not
its header, so Open works with the header scrolled away. The screen watches the item's
copy (`observeReadingCopy`): one made while it's open is what Open uses offline.

**G2. Pin.** The item's `pinned` (a user field, synced since 1.0, with nothing to set it)
is set by Pin and Unpin, on the item's bar and in a row's menu. Pinned items head Later
under **Pinned**, then the days as before; a pin shows on the row.

**G3. Defaults.** Open Articles In is **Safari** by default: the page as its site shows
it, and the copy offline (back to Reader the next day, G6, §5.15). Download on Cellular is **on** by default: an article saved on
the way is there to read later, offline; with it off, a copy waits for Wi-Fi as before,
and runs as soon as Wi-Fi is back (not when the pipeline next wakes, up to an hour on).

**G4. Copies.**
- *A paper copied whole.* arXiv's pages (LaTeXML) nest an article's paragraphs in
  sections in sections, and the copy kept the one subsection with the most text (an
  appendix's proof). `ReaderHTML` now takes the element LaTeXML names (`ltx_document`),
  and, for any page in sections, climbs from the best-scored element through `section`,
  `article` and `main` while that holds a quarter more of the page's paragraph text.
- *Formulas.* MathML was dropped, leaving "we show that is a subspace of ."; it's now
  kept, its elements and drawing attributes only (WebKit draws it), its TeX source
  (`annotation`) left out; a paper's equation tables are laid out without cell borders.
- *Long pages.* A page read for its copy may be 10 MB (other reads stay at 3 MB): a
  paper's MathML is large.
- *A highlight on a saved article.* Safari's colour bar now sends the page as shown with
  the highlight; where the article has no copy, or only one the app fetched, the
  Ingestor keeps that page and queues the copy (`adoptSourcePage`), as it does when the
  article is saved again from Safari. Before, an article saved without a copy (on
  cellular, or turned away by its site) never got one from Safari.
- Debug builds log each copy (`⏱ reading copy host 1.2s made`).

**G5. Times with minutes.** Quiet from, Quiet until and the Weekly Review's time are
time pickers (hours and minutes), kept as the hour keys of 1.0 plus
`moments.quietStartMinute`, `moments.quietEndMinute` and `moments.reviewMinute`, so
settings made before stay as they were. Reminders before shows and trips keep their
choices ("The day before at 18:00"), as Calendar's alerts do.

### 5.15 Dec 9: Reader first, with a way out

Why the Reader again: people save an article to read it later, often away from a good
connection, and the copy is the reason to save it here and not in a browser's bookmarks.
It opens at once, without ads, cookie banners or sign-in walls, offline the same as
online, in the type and theme the person chose, at the place they reached, with their
highlights drawn. Instapaper, Matter and Readwise Reader open their own reader first, as
Pocket did, so people who come from them expect it. What G3 answered was a copy that
missed most of an arXiv paper (fixed in G4): the cure for a wrong copy is to notice it,
not to stop using copies.

**G6.**
- *Default.* Open Articles In is **Reader** again. Online, an article opens as the page
  where it has no copy, isn't an article (videos, products, posts) or its copy isn't
  whole (below); offline its copy opens, whatever it is. Settings › Reading › Safari stays
  for people who want the site itself.
- *A copy that looks short.* When a copy is made, its words are weighed (CJK characters
  three times) against the page's text found when the article was saved
  (`item.contentText`): a copy under 40% of it, where that text has at least 1,500, is
  marked `looksIncomplete` in `copy.json`. A copy made from Safari's page that looks
  short is compared with the page fetched, and the longer kept. A copy is whole
  (`ReadingCopy.isComplete`) when it's made the current way (`currentVersion` 2, since
  G4) and doesn't look short. Online, an article whose copy isn't whole opens as the
  page, and opening its item makes the copy again quietly (an automatic Refresh Copy),
  as Download on Cellular allows: once per run of the app, and, for one that came out
  short again, not within a day of the last try. The extraction stage queues a copy
  that isn't whole, as it does a missing one, and an update (O5) of one that looked short
  makes it afresh, not asking the site whether it changed.
- *The way out, in the Reader.* The compass in its bar is now **Open Page**, in words.
  The article ends with "Something missing? Open the original page." (a line of the
  app's own, not part of the text highlights are found in), for what a copy can't carry:
  comments, videos, interactive charts, a part it missed.
- *Highlights.* A highlight's card, tapped, opens the Reader at it wherever the copy is
  whole and holds it, online too and whatever Open Articles In says, since the Reader
  always draws it; else the page at its text fragment.
- *The item's bar stays* (Share and Pin leading, Open trailing; Mark as Done top
  trailing): Open, used on almost every visit, is where the thumb rests, as Mail's
  compose button is; Mark as Done, which ends the item's time in Later, stays out of the
  way of a stray tap; Edit Details is rare and stays in the More menu. Open says
  **Read** in words (**View** for a photo), not an icon like Share's and Pin's: it's the
  button nearly every visit is for. VoiceOver names what it does (Open in Reader, Open
  Page, View PDF); held, it still lists the other ways.

### 5.16 Dec 9 device test: PDFs from Safari, Medium, arXiv's HTML

From the iPhone log of Dec 9: Safari on iPhone shares a PDF as nothing at all (a property
list with no page script results), so the share sheet relies on the PDF the Safari
extension noted (`RecentDocument`).

**G7. PDFs from Safari.**
- *Saved late.* The toolbar's save asked the PDF's tab for its page (`tabs.sendMessage`,
  then `scripting.executeScript`), which Safari left unanswered for minutes, holding the
  save (it reached Later 2–3 minutes on). `background.js` no longer asks a PDF's tab
  anything, and asks any other tab for at most 1.5 s, 2 s to run `content.js`, 1.5 s again
  (`within`): past that the link is saved alone and Laterwise reads the page itself. The
  PDF is noted at the click as well.
- *The wrong PDF.* A PDF noted, then saved from the toolbar, stayed noted for 20 minutes;
  a second PDF, which the extension couldn't see (no access to its site) or hadn't noted
  yet, was then shared as nothing, and the sheet filled in the first ("Already in
  Laterwise"). Saving a PDF from the toolbar now spends its note. Where the sheet fills one
  in, it says so ("this is the PDF last open in Safari. If it isn't the one on screen, save
  it with Laterwise in Safari's Extensions menu"); where nothing came, it says how to save
  a PDF from Safari.

**G8. A story in parts.** Medium splits a story at each section break into blocks of
their own, and the copy kept the largest (from its fourth chapter on). Inside the page's
article (`<article>`, `role="article"`, or a schema.org article's `itemtype`), the Reader
now climbs through any wrapper to the element holding all of the article's paragraphs
(each step adopted where it adds at least 100 weighted characters, or 5%, with link
density under a third). `ReadingCopy.currentVersion` is 3, so copies made before are
made again.

**G9. Descriptions.**
- *A page that doesn't describe itself* (no `description`, `og:description` or
  `twitter:description`; a paper's HTML, many blogs) is described by what it says first
  (`ReaderHTML.lead`): its abstract where it has one (`ltx_abstract`, `abstract` in a
  class or id, `role="doc-abstract"`, or a section headed Abstract, Summary, 摘要, 概要,
  要旨, Zusammenfassung, Résumé, Resumen), four sentences of it; else its first paragraph
  that says something (80 weighted characters or more, few links), three sentences; at
  most 600 or 450 characters. Saved from Safari, it's read from the page as shown. Not for
  shops. It's the page's description, never a paper's abstract: an abstract is only what a
  page states.
- *A paper's web page.* arXiv's HTML (`/html/<id>`) names no authors, date or abstract in
  its tags: like its PDF, it now gets them from its abstract page (`PaperLink`), keeping
  its own words and link, so it shows its authors, arXiv and its Abstract.
- *The item's screen* showed nothing under such a page's title: without Apple
  Intelligence the summary is the page's first 240 characters, which the screen hides as
  a repeat, and the page's description was never tried. It now takes the first candidate
  that isn't a repeat.
- `PipelineRunner.extractVersion` is 2: links saved in the last two weeks are read again.

**G10. Widgets' background.** Watching and Next Actions were drawn on a grey fill
(`.fill.tertiary`); they're now on the system's solid background (white, or black in
Dark), as Apple's own widgets are, to be read at a glance over any wallpaper. Blending
with the wallpaper is the person's choice: a clear or tinted Home Screen (iOS 26) takes
the background away itself. There, the header and what's news (a drop, back in stock,
under target) take the person's tint (`widgetAccentable`), products' pictures are faded
into it (`accentedDesaturated`), not flat blocks, and a change says itself without colour
("↓ $17.00", "Back in Stock"). The Lock Screen and StandBy draw widgets their own way.

**Also, from the review.** A copy is measured against the page's readable text, from the
page it was made from (`ReadableText`: its largest `<article>`, else `<main>` or body,
less menus, headers, footers and asides), not the text found at saving: for a page saved
from Safari that was its first 4,000 characters as shown, menus included, which would
have marked short articles incomplete and opened them in Safari.

### 5.17 PDFs from Safari, kept PDFs, and the Offline Copies list

**G11. The PDF in front, from the share sheet.** Safari on iPhone and iPad shares a PDF it
shows as nothing at all: one property-list attachment whose page-script result is empty
(the device log: `page script item: [nothing]`), with no title, no link and no file. Its
PDF viewer runs no script, so the share extension's page script never runs there, and
Safari then offers nothing else. Neither the share sheet nor anything else can ask Safari
which tab is in front: the only places that know are Laterwise's own button in Safari
(its tab, as the tap allows) and what the Safari extension notes as tabs change.

So the extension notes the PDF in front (`RecentDocument`) and the share sheet saves its
link when Safari shares nothing. The note was kept 20 minutes, a guess at how long a PDF is
read before it's shared, because the extension can't always tell when the PDF is left: it
sees a tab's address only on sites it's allowed on, and Safari may stop it between
pages. That guess is what saved the PDF before when another was in front. Now:
- *What's in front is told by what was noted after it, not by the clock.* Every ordinary
  page notes itself as it's shown or used (`RecentPage`, from `content.js`); the share
  sheet takes the PDF only while no page was noted after it (`RecentDocument.inFront`).
  A PDF coming back in front is noted again, however recently it was before (the
  extension no longer skips one it noted within the minute). A 3-hour bound remains for a
  note the extension never got to replace.
- *The tab in front in the window in use*: on iPad, Safari's other window loading a PDF
  isn't noted, and a window coming into use notes its tab (`windows.onFocusChanged`).
- *A save doesn't forget the PDF*: sharing it again says it's already in Laterwise, which
  is true; the earlier "forget on save" left the next share empty.
- *No more hints in the share sheet* about which PDF it is: it's the one in front, or
  nothing (then, as before, the sheet says nothing was shared).

On the person's three ideas: forgetting after each save (1) and noting every page as it
opens (2) are what this does, with the share sheet checking which note is newest; more
channels between the extension and the app (3) wouldn't help, since each save already goes
alone (its own envelope) and the gap is only what Safari tells the share sheet. Laterwise's
button in Safari remains the surest way for a PDF: it reads the tab as it's tapped.

**G12. Saved PDFs open offline.** A PDF's link (an arXiv paper's, a ticket's, any `.pdf`)
now keeps its PDF as its offline copy (`reader/document.pdf`, with `copy.json` saying
`isPDF`), made by the reading-copy stage, as Download on Cellular allows, and backfilled
for links saved before. Only a whole PDF: a sign-in page in its place, or one past the
25 MB a document is fetched to, isn't kept. It's downloaded once: the PDF Extract fetches
to read its details is set aside (`fetched.pdf` in the item's folder) and kept as the copy,
or removed when no copy is wanted. (An arXiv paper's details come from its abstract page,
so its PDF is fetched only for the copy.) Refresh Copy downloads it again, by hand. A link saved with its PDF (from Safari, or after
a sign-in) needs none. Read opens the PDF in the viewer: offline always, and online unless
Open Articles In is Safari; Open Page stays in its menu. Rows and the item's screen say
"Available Offline". PDFs aren't packed into iCloud copies (a pack holds an article).

**G13. Settings › Reading › Manage Offline Copies.** In place of one Remove Offline Copies
button, a list of every copy and PDF on the device (`OfflineCopiesView`), read from the
copies themselves, so it also works in the Mac's Settings window:
- grouped by site, the sites taking the most room first, each header with its total;
- each row with its title, size, PDF or not, and when it was made, largest first;
- the total at the top;
- swipe or the context menu to delete one;
- on iPhone and iPad, Select (as in Photos and Files), then a site's Select in its header,
  or Select All, and Delete in the bottom bar with the count chosen;
- on the Mac, rows are chosen as in any list (click, ⌘-click, ⇧-click, ⌘A), with Select
  All, the count and size chosen, and Delete… under the list, and the Delete key;
- every deletion confirmed with the room it frees.

A copy deleted here isn't made again by itself (a `.reader-removed` mark in its folder,
cleared when a copy is made again), only with Make Offline Copy on its item, or a new save
from Safari.

### 5.18 Button colours and Next Actions rows

**G14. One rule for button colours**, Apple's in iOS 26, rather than one colour for all:

| Where | Style |
|---|---|
| Bar buttons (Done, Share, Open Page, Select) | the label's colour on glass (the system's) |
| A sheet's one main action (Save, Add) | filled with the accent |
| Buttons and links in the page (Show All, a site's Select) | the accent |
| Deleting (Delete, Move to Trash) | red, and only these |

The coral accent stays: it's the brand, and it reads well for selection, highlights and
progress. Screenshots' search drew its bar buttons (Select, Select All, Cancel) as coral
capsules beside a red Trash, so the whole bar read as a warning; they're now glass
buttons in the label's colour, as Photos draws them, and its in-page Done is neutral.

**G15. Next Actions rows.** A reminder that only says "Read it" (or "Come back to it")
showed those words on every row, and its time beside the item's title, which squeezed the
time onto two lines. Now (`ActionContext.headline`, `ActionRow`):
- the item's title on the first line, on one line, after an icon for what it is: a book
  (articles, pages, PDFs), a cart (products), a ticket, a plane, a pin, a fork and knife;
  VoiceOver reads "Read it: <title>";
- the time alone on the second line, short and never wrapped: "Today, 20:00", "Tomorrow,
  09:30", "Fri 20:00" within the week, else "Dec 24, 20:00"; upcoming in the accent,
  missed in red; a product's price after it;
- an action with words of its own ("Call the dentist") keeps them, with its item or group
  after the time, cut short before the time is;
- the Next Actions widget shows the same first line.

**Also, from the review.** A copy deleted in Settings › Offline Copies isn't brought back
by another device's iCloud copy (`SyncStore.placeReadingCopy`); Refresh Copy on a PDF says
it was updated, not made.

### 5.19 Highlights put on the page before

**Reported (Dec 9 device test).** A dev.to article was saved with a highlight. A Medium story
was then opened in the same tab and text highlighted there. That highlight joined the dev.to
item, and the dev.to highlight then showed "No longer on the page". The log shows both halves:
- the share sheet paired the Medium words with a selection note carrying dev.to's address;
- a Safari save rebuilt dev.to's copy from a page that didn't hold the dev.to highlight.

**How a page is told.** Never by an index or a list of cached pages. Each note and save
carries the address the page script read from the page (`document.URL`). The share sheet
pairs shared words with the latest selection note whose words match; the app joins a
highlight to the item saved for that address. So a wrong address on one message puts the
words on the wrong page. The fix checks the address at every step instead of trusting it.

**G16. Checked at each step:**
1. **Safari extension** (`background.js`, `isShownPage`): a selection or page note, a mark
   (colour bar) or a toolbar save is kept with its address only when that address is on
   the site Safari says the tab shows (`sender.url`, `sender.tab.url`). A note that isn't
   is dropped; a mark says it couldn't be saved; a toolbar save keeps the tab's own link
   without the other page's words or HTML. `content.js` notes a selection only on the page
   on screen.
2. **Share sheet** (`RecentSelection.find`): a selection note isn't used once a page on
   another site was shown after it (`RecentPage`). The same site's next page doesn't
   count, since some pages change their address as they're read.
3. **Reading copy** (`ReadingCopyMaker.isSamePage`): a page Safari handed over becomes the
   item's copy only if it doesn't name another site as its address ("og:url") and it
   holds every highlight the copy in place holds. Otherwise the item's own page is
   fetched, so a copy is never rebuilt from another page.

4. **Refresh Copy** (`ReadingCopyMaker.update`, `copyHolds`): an article much shorter than
   the copy still kept the copy, to guard against a paywall's teaser. Now it keeps the copy
   only when the copy holds the article's words, as a teaser's are. An article the copy
   doesn't hold at all replaces it, so a copy taken from another page can be repaired.

**G17. The same site (second report, Dec 9).** Two dev.to articles opened one after the
other in a tab: the second article's highlight joined the first's item. G16's site check
can't tell two pages of one site apart. The cause: dev.to changes articles without loading
the page, and gives the new one its title and description but keeps the first article's
canonical link. The app matches a highlight to an item by its address *or* its canonical
link, so the second article's words went to the first. The Safari extension's page script
only distrusted the head when none of its tags had changed.
1. **Page script** (`content.js`): each head tag is told on its own. Once the address has
   changed, a tag still as it was when the page loaded is the first page's and isn't sent:
   its canonical link (unless it names this page's own path), title, description, authors
   and structured data. The share sheet's script (`PageCapture.js`) already drops the
   head when its canonical link or "og:url" still names the page that loaded.
2. **App** (`Ingestor.trustingCanonical`): a canonical link that leads to a saved item
   other than the capture's own address is used only when that item holds the words
   selected (or most of the page's text) in its saved text or reading copy. Otherwise it's
   dropped, so the capture is saved as its own page under its own address. The same
   article at another address (an AMP page) still joins.

**Items already affected.** Delete the stray highlight from the item, then choose Refresh
Copy: the copy is read from the item's own page again, and its highlights are found.

### 5.20 Highlights in Safari, Open Page, headlines (G18–G20)

**G18. The colour bar and highlights in Safari.** The page script asked Laterwise once, as
the page loaded, whether to offer the colour bar and which highlights to draw. On a new
tab, or the first page after a build, Safari was still starting the extension and the
question went unanswered; the background script read that as "not Pro", so the page had
no bar and drew no highlights until it was loaded again. It looked as if the extension had
quit; the logs show no crash.
- The background script now replies `{ok: false}` when Laterwise can't be reached, never
  "not Pro".
- The page script (`askForMarks`) asks at load, again after 3 and 8 seconds until it's
  answered, when words are selected on a page not answered yet, and when the page changes
  its address without loading. At most every 2.5 seconds, and every 15 seconds after "not
  Pro" (in case the user subscribes).

**G19. Open Page from the Reader.** Opened at a highlight (tapping it on the item), the
Reader's Open Page now opens the page's text-fragment link: Safari scrolls to that
highlight and marks it and the item's others, even before the extension draws them in
their colours. Opened for no highlight, the page opens as it is.

**G20. Headlines.** Medium (and other sites) give a story a `<title>` for search engines
that isn't its headline: "2011 Mac mini Home Cloud & Offline AI Server (₹770/Yr) | Medium"
over "I Turned a 15-Year-Old Mac mini Into an 11W Private Cloud…". Both page scripts now
send the page's top heading (`laterwise:headline`; the article's `h1`, else the page's),
and the extractor reads the same from a fetched page. `PageHeadline.title` uses it when:
- it's 4–300 characters, isn't the site's name or the title's site part, and the title
  doesn't already hold it ("Headline | Site" stays as it is);
- it shares at least two words with the title (pairs of characters in Chinese and
  Japanese), so a section's or another story's heading is never taken;
- the page isn't a product's: a shop's title and name come from its own data.

An item saved before is retitled when it's saved again from Safari or the share sheet,
unless its title was typed.

**G21. A page shared without its link.** Shared from Safari, a dev.to article came to the
share sheet as its title alone: Safari's page script returned nothing (as it does when the
script runs past the time Safari waits), and there was no note of the page from the
Safari extension to find it by, so the title was saved as a note. A colour highlight then
made a separate item for the page, and seemed to miss the one just saved.
- **Page script** (`PageCapture.js`): the page's HTML, for its reading copy, is copied only
  for a page of ordinary size (15,000 elements, 1 MB), with half the time budget still to
  spare, and dropped if copying it ran long; the link, title and tags always come first.
- **Notes of the page** (`content.js`, `background.js`): a note of the page on screen, or
  of words selected, is answered `{ok}`; one Laterwise didn't keep (the extension still
  starting) is sent again, up to three times over about ten seconds, while the page is
  shown. A note whose address the tab doesn't show yet is checked again a moment later
  against the tab, instead of being dropped.
- **Colour highlights** (`background.js` `save`): one that didn't reach Laterwise is sent
  once more a second later; one Laterwise answered is never sent twice.

**G22. Highlights on the page opened from the Reader.** Opened with Read (not at a
highlight), the Reader's Open Page opened the page bare, leaving the highlights to the
Safari extension; on a page opened from another app it may not answer within the eight
seconds the page asked for.
- **Open Page** now opens the page's text-fragment link for all the item's highlights
  (G19's, extended): Safari marks them itself, with or without the extension, and scrolls
  to the first: the one the copy was opened at, else the first saved. The extension, once
  it answers, draws them in their colours and Safari's marks give way.
- **The page script** asks for highlights at load and then, until answered, after 3, 6,
  10, 15, 22, 30, 45 and 60 seconds, and whenever the page is shown again.
- Development builds note each request the Safari extension answers (the site, whether
  Pro, how many highlights) and each save, in the log printed when Laterwise comes to the
  front.
- **A highlight made in Safari** (with its colour bar, its toolbar button or the share
  sheet: `CaptureWriter.keepHighlightForSafari`) is added to its site's highlight file at
  once (`HighlightIndex.add`, Pro), so a reload draws it even before Laterwise has opened
  and saved it; the app's next write of the files, from its library, replaces the entry.

**G23. Highlights in Safari kept in step with Laterwise.** Two cases drew the wrong
highlights. (1) A highlight added in the Reader, then Open Page: Safari switched to the tab
already showing the page, without loading it, and the page script, answered once, never
asked again. (2) A reload, or a new tab, when Laterwise didn't answer the page script:
nothing was drawn, or only Safari's own text-fragment marks, all in one colour.
- **Asked again when shown** (`askForMarks(true)`): whenever the page is shown again (its
  tab chosen, Safari back in front, back-forward cache), even if answered, at most every
  2.5 seconds; a question inside that moment is asked when it has passed, not dropped.
- **Made to match** (`applyHighlights`): Laterwise's answer is the list. Highlights deleted
  or recoloured since are taken away and drawn again; new ones drawn; one just marked on
  the page that Laterwise hasn't saved yet stays. Without Pro, none are drawn.
- **A copy kept by the extension** (`browser.storage.local`, the `storage` permission; not
  the page's storage, which its scripts could read): each page's highlights as Laterwise
  last gave them, and each one marked and saved on it, so a reload draws them at once and
  even if Laterwise doesn't answer. A page with no highlights keeps nothing; without Pro,
  the copy goes. Until Laterwise answers, Safari's own marks from an Open Page link stay,
  for highlights made since in Laterwise that the copy doesn't have.
- Development builds log every message the Safari extension receives (its kind and site),
  so a question that never reaches Laterwise shows as missing.
- **Share sheet**: when Safari shared a page with neither results nor link
  (`SharedContent.safariGaveNoLink`), it waits up to three seconds for the extension's
  note. If none names the page, it says Safari didn't pass the link and that saving keeps
  only the words; sharing again saves the page.

**G24. The tab in front, noted by the extension itself.** Two arXiv PDFs shared from new
tabs, then the paper's HTML page from another: the page failed. Safari's share script
returns nothing on arXiv's pages (and sometimes on a tab just opened), and a PDF always
comes with nothing, so the share sheet relied on notes: the PDF noted in front, cleared
only when the background script remembered noting it (forgotten once Safari stopped the
script), and the page note, sent by the page once loaded. A page shared before it had
loaded found the PDF before it, or nothing at all.
- **`RecentTab`**: the background script notes the tab in front, its link and title, as
  Safari tells of it (a tab chosen, a window in use, an address, a title, loading and
  loaded), whatever it shows, and before the page has run anything. Only changes are sent;
  one not kept is sent at the next. A private window's tab or a browser page clears it.
  The note of a PDF tab is also its `RecentDocument`; any other tab's clears that one. The
  older `document` message is gone.
- **`RecentDocument.inFront`**: the PDF only while the latest note (the tab's or the
  page's) is the PDF's own address.
- **`SharedContent.useTab`**: a Safari share with no link and nothing else, or the page's
  title alone, is saved as the tab in front; never words of the page (a selection, which
  `RecentSelection` places), nor anything another app shared. The share sheet's wait for a
  note now also takes the tab and PDF notes.
- content.js no longer notes a PDF as a page.
- **Safari's share script made quicker**: the headline is read as written, not as shown,
  which laid the whole page out first; a paper's page (citation tags, arxiv.org) skips the
  product name, picture and price, which do the same.

**G25. The toolbar button never silent.** On one site the button did nothing while the
share sheet saved the page. The log has nothing at all from the Safari extension in that
while, not even the tab coming in front, which points to Safari not running the extension
for that page (not allowed on that website, or a private tab) rather than a failed save.
- **An answer on the page**: when no content.js answers (a page open before the extension
  could run on it, or one Safari no longer answers), the "Saved" or "Couldn't save" note is
  shown by a script of its own (`tellPage`, `showSaveResult`). A tap on a page whose
  address Safari doesn't give the extension says "Couldn't save" instead of nothing.
- **Logged** (development builds): each tap (`tapped`), and a save Laterwise refused or
  couldn't write, with why. A tap that never reaches Laterwise shows as missing.

**G26. A background that wakes again.** With Laterwise allowed on every website and no
private tab, the extension went silent mid-session and stayed so for every page opened
after: no toolbar save, no colour bar, no notes for the share sheet. The log shows its last
message, then nothing, not even tabs coming in front: the background had stopped, and
Safari didn't start it again. Safari's extension service workers are known to be stopped
and then not woken (Apple's developer forums; a fix in Safari 17.6 for background pages
that stopped answering after about 30 seconds). The manifest now declares the background as
a non-persistent page (`"scripts": ["background.js"], "persistent": false`), as Apple's own
template does; Safari unloads it when idle and loads it again for the next event. The
script uses nothing a worker has that a page doesn't. Its errors, unlike a worker's, show
in Safari's Web Inspector.

**G27. Nothing a page holds stops the extension.** After a fresh start of Safari the
extension went silent again, and again right after an arXiv HTML paper was shared, which
Safari's share script also returned nothing for (as on every arXiv HTML page so far). The
last thing either script handled was that page. What it holds that others don't: a huge
page of equations, and math letters made of two UTF-16 halves, which a cut at a fixed
length (an excerpt's 4,000, a tag's 1,000) can split. A string Safari can't pass on leaves
the share script's results empty, and may break the extension's messaging.
- **Clean text**: every message to Laterwise (`native` in background.js) and the share
  script's results (`nextmarkWellFormed`) are made well formed first: a lone half becomes
  U+FFFD, control characters go.
- **Calls that end**: each native message gives up after 10 seconds (a save after 20, and a
  save not answered isn't sent again, as it may have been saved), so questions Laterwise's
  side never answers don't pile up in the background script.
- **Bounded work on big pages**: the page's words are read as shown only on a page under
  5,000 elements, else as written, at most 20,000 text nodes; the headline as written; no
  HTML copy of a page over 15,000 elements or of an arXiv paper (Laterwise makes that copy
  from arXiv); no product name, picture or price on a paper's page. Both in the share
  script and in content.js.
- **Logged** (development builds): each time Safari starts the background script
  (`started`), so a silence with no start after it shows Safari didn't start it again.

**G28. A colour chosen, followed to the end.** After a fresh start of Safari, colours chosen
on the first page saved nothing, while the extension went on noting tabs, pages and
selections, and the share sheet saved the page. Nothing reached Laterwise from the colour,
and the log couldn't tell where it stopped.
- **An answer on the page**: if the extension doesn't answer a colour within 25 seconds,
  the page says it couldn't be saved, as it does when the extension refuses it.
- **Logged** (development builds): the colour reaching the background script
  (`marking`); the save arriving in Laterwise, with its site and the size of its page copy
  (`save arrived`); and a save the background script couldn't deliver, with its error
  (`save didn't arrive`).

**G29. Light highlights; one page script.** A review of the extension's whole path (page
script → background script → Laterwise's handler → App Group → app) found the colour save
to be the only large message: each highlight sent the page as shown, up to 2 MB, through
both of Safari's message channels, and these were the messages that went missing while the
small notes (tabs, pages, selections, highlight questions) got through. Separately, the
toolbar button runs content.js again in a page whose copy didn't answer within 1.5 s, which
could leave two copies running (two bars, a highlight saved twice).
- **A highlight carries the page copy once per page**: with the first highlight saved from
  it (or the toolbar save), then not again until the page is loaded again; a save that
  failed sends it again. At most 1 MB (was 2 MB), and none from a page over 15,000
  elements (G27).
- **content.js runs once in a page** (`__laterwiseContentRunning`): a second run returns at
  once; the copy already there answers.

**G30. Shares without the page script's results.** Every share in the device logs, by site:
the share script's results never came from an arXiv HTML paper (4 of 4), sometimes not from
dev.to (4 of 6) or a shop (laneige, once), and always came from light pages (Medium, blogs,
veloworkspaces.com). The same dev.to article failed and then worked later. The script does
next to nothing on an arXiv paper (no product lookups, no copy, a bounded walk of its words),
so the likely cause is Safari's: it shares a busy page (still loading, or running its own
scripts) without waiting for the script. Since G24 the share sheet then saves the tab in
front by the extension's note; what was lost was what only the page could tell.
- **The extension's page note carries what the page shows** (`RecentPage.details`): its
  headline, and on a product's page (by its tags, structured data or shop) its shown name,
  variant, picture and price, looked for once a minute at most per address, again while a
  product's price isn't shown yet. The share sheet uses them when Safari sent no results and
  the note is of the very same address (`useShownDetails`), so a variant's price isn't
  another variant's.
- **The share script sends no nulls** (no lang or canonical link is left out, not null):
  Safari passes the results as a property list, which has none. Its budget is 0.8 s (was
  1.2 s); the page copy is made only within its first 0.32 s.
- **Diagnostics** (debug builds): how long Safari took to give the share item, the error it
  gave if any, and how long the script ran ("page script item: … in 0.4s script 85 ms").
  "results none" with no script time is Safari not running the script, or not waiting for it.
- **Confirmed on device (Dec 10):** after this change every share came with the script's
  results, in 0–15 ms: two arXiv HTML papers, an arXiv PDF, dev.to articles and a laneige
  product, all of which had come without them before. The arXiv results had 6 and 7 keys,
  the missing ones being the language and canonical link the script used to send as null.
  So the cause was the nulls, not Safari's timing: Safari dropped all the results for one
  null value. The shown details stay as the fallback for a share that comes without them.


**G31. Pre-release review (Dec 10).** All 1.1.0 changes looked over again for crashes,
freezes, privacy and release settings:
- **Clean:** no forced unwraps, forced `try` or casts, no blocking waits in the new code;
  every share-diagnostics call is in debug builds only; no database migration in 1.1.0
  (new fields are optional, so 1.0 devices read 1.1's data through iCloud); the Reader
  runs no script of a saved page, and its own scripts run in a world the page can't
  reach; every string is translated in all six languages with matching placeholders; the
  privacy manifests need nothing new (file sizes aren't a required-reason API).
- **The Safari extension's debug notes** (a tap, a colour chosen, a failed save) went to
  Laterwise in App Store builds too, one more message each, read by nothing. Laterwise now
  answers the extension's start with whether it's a development build, and only then are
  they sent.
- **Update Saved Copies in the background:** the task's expiration handler is set the
  moment the system starts it, not after a hop to the main actor; a task ended before it
  had one would end the app.
- **Version 1.1.0, build 15**, submitted Dec 16 (1.0.2 shipped as build 10; raised to 12 on Dec 10; build 13 was uploaded to App Store Connect without the G45 fix, so 14 on Dec 14; 14 went to TestFlight without G55–G56, so 15 on Dec 15). The G58 list fix ships in **1.1.1**, with G59–G60 (search reads whole articles, Later's search included), all as **build 16** (never uploaded before them, so it keeps its number), so 1.1.0 could go to review before the holidays. The Safari extension's manifest says the same version as the app: 1.1.0 in build 15, 1.1.1 in build 16.
- **What's New** (§7) listed work not built (A1–A6, B1–B2) and the Redeem Code button,
  which is hidden: redrafted to what's built.

**G32. Second pre-release review (Dec 10).** Everything since G31: the Redeem Code button
dropped, search terms (B1, B2), paper pages and Crossref (A4, A5), PDF details (A1, A2),
keyword chips (A6), publishers' readers, and the Details layout.
- **Sound:** the `v8-search-terms` migration only creates an empty table and its triggers,
  so it's instant on any library; the table is outside `SyncCatalog` and lists don't
  observe it, so its background fill neither syncs nor redraws a screen; the fill writes
  25 items a transaction, so a save waits one batch at most. Crossref requests carry only
  the DOI, through the ephemeral session (no cookies) with the app's generic user agent.
  A reader's PDF is fetched only where copies may be downloaded (Download on Cellular). A
  1.0 device ignores the new `keywords` in an item's fields; if it edits that item, the
  keywords are dropped until the item is read again (derived data, harmless).
- **Keyword chips** were navigation links, several in one list row: iOS opens only one
  link per row, so a tap could open another keyword's search. They're buttons now, and the
  screen pushes Search.
- **A Subject's journal:** "Annual Report, 2021" read as a citation made a report a paper
  published in "Annual Report". A citation's head is a journal now only beside a DOI or by
  its name (Journal, Proceedings, Transactions, IEEE, 学报…).
- **Placeholder titles:** every title under three characters was dropped, so a two-character
  Chinese or Japanese title (日记) was too. Only two ASCII letters are now.
- **Keywords section:** shown for a paper only. A document's keywords are a tool's or a
  template's (Laterwise's own book exports carry the book's name and author).


### 5.21 Dec 10: formulas in highlights, the Mac Reader, papers, Mac dates (G33–G36)

**G33. Formulas in highlights.** Safari copies a selection with a formula a symbol per line
("bounded by\nΔ\n, we show that\nn\n=\nO\n(\nH\n2…"), and that was the highlight's text.
Now a shared page script (`laterwiseMathText`, the same block in `Extensions/Shared/Highlights.js`,
the Safari extension's `content.js` and the share sheet's `PageCapture.js`; a test keeps them
alike) writes each MathML formula on one line, as it reads: "n = O(H²/ϵ² (Δ + log 1/δ))".
- **Rules:** scripts as ² and ᵢ where Unicode has them (else ^(…), _(…)), fractions as a/b
  with brackets where needed, √, accents, sums and integrals with their limits, spaces
  around relations and operations, none for a minus sign or f(x). A formula partly selected
  is taken whole. The TeX beside it (`annotation`) is never read.
- **Finding highlights:** the page script reads each formula on one line when it looks for
  a highlight's words, and marks the formula as a whole. The Reader copy's text writes
  formulas the same way (`MathLine.swift`; a test runs the page script through
  JavaScriptCore and checks the two agree).
- **Highlights saved before:** they're still found, by comparing without brackets, slashes,
  roots, accents and raised or lowered characters, in Safari, the Reader and when a copy is
  updated. They're shown with their symbols put back on one line (`HighlightText`), in the
  item, the Reader, Copy and the Markdown export; their saved text isn't changed.

**G34. The Mac Reader in a window.** The Reader was a sheet of fixed size, and its toolbar
didn't show Open Page. On the Mac it now opens in a window of its own (`ReaderWindow`,
`WindowGroup(id: "reader", for: ReaderWindowRequest)`): resized, zoomed and full screen like
any window, one per article (opening the same article again brings its window to the
front), and opened again after a relaunch. Highlights, Appearance, Share and **Open Page**
are in the window's toolbar; the window's own close button replaces Done.

**G35. The Reader for long reading and papers.** In the Reader's style, so every copy
already saved gets it:
- Formulas in a math face (STIX Two Math), display equations centred, an equation's number
  to its side in a softer colour; wide ones scroll rather than overflow.
- Tables with their caption above, header cells tinted and figures in tabular digits; code
  in a monospaced face on a tint, scrolled rather than wrapped; figure captions left
  aligned; diagrams on white in the dark theme, where black lines would vanish.
- Headings spaced and weighted for scanning, hyphenation, footnote marks that don't open
  the line spacing, long links that wrap.
- **Increase Contrast** (Accessibility) honoured: black or white text, darker secondary
  text, stronger rules, in each theme.
- **Progress:** the bar at the top, and "38% · 12 min left" at the bottom (220 words a
  minute), hidden while words are selected.
- **Distraction-free on iPhone and iPad:** the bars and status bar hide as the article is
  read on, come back on scrolling back, a tap on the text, a selection, or the article's end.

**G36. Mac dates.** The Mac's date field writes some languages' dates with spaces for
single digits ("2027/ 1/ 1" in Chinese and Japanese). A shared `DateField` shows the date
as iPhone does, in each language's own words ("Jan 1, 2027", "2027年1月1日"), and opens a
calendar; the time keeps the Mac's own field. Used for the reminder's own time, a next
action's due date, a plan's date and corrected dates. Every other date the app shows is
written by the system's date formats, which have no such spaces; the fixed formats in the
code only read dates from pages and files.

**G37. Reader Appearance panel.** Its Font, Theme and Line Width rows were segmented
controls, which on the Mac size to their words and so didn't line up or fit the panel, and on
iPhone shrink long words ("Automatisch") to fit. Each choice is now a tile of equal width: a
preview (the font's "Aa", the page's colour, the line's width) with its name under it, which
shrinks a little rather than overflowing, and the chosen one outlined in the accent colour.
Text size shows the size between Smaller and Larger. The panel keeps its 320-point width, caps
text at the first accessibility size and scrolls if it's ever taller than the screen. Same
panel on iPhone, iPad and Mac; no new strings.

**G38. Formulas at large text.** At a large Reader text size a display formula wider than the
column ran over the text and its equation number: WebKit doesn't scroll a `<math>` element
itself. The Reader now puts each display formula in its own scroller (an equation's formula
cell scrolls, its number stays put), and a formula grows to its own width inside it, so short
ones stay centred and long ones scroll sideways with their highlight. MathML also drops the
spaces at the ends of a text run ("f(x)for allx"); the Reader keeps them as fixed spaces. Both
happen when the Reader opens, so existing copies benefit; highlights are unaffected, since
the words don't change.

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

Apple's review slows over the holidays, and offline reading adds about 3 weeks, so 1.1.0 is
aimed at early February. There's no 1.0.3: the quick fixes ship in 1.1.0.

| Week | Work |
|---|---|
| Dec 1–6 (done) | Shopping fixes (E1–E3); Screenshots search (D3); Compare polish (D4) |
| Dec 7–11 | Done: chart dates (D5), Redeem Code (D2), review moments (D1), variants (E4, E5). Done too: every scanned page kept (C1), reading order (C2), roman numerals (C5), line placement (C3), `PageTextLayout` (C4) |
| Dec 14–18 | PDF metadata (A1–A3); landing-page rules (A4); reading copies (O1) |
| Dec 21 – Jan 1 | Search migration (B1, B2); Crossref (A5); keyword chips (A6); the Reader (O2) |
| Jan 4–8 | Back-in-stock alerts (E6); articles open in the Reader, highlights in it (O3, O4) |
| Jan 11–15 | Watching widget (E7); updates, re-anchoring and storage (O5–O7) |
| Jan 18–22 | Checks by eye: Screenshots search, Compare, the Reader in Airplane Mode (D3, D4, O1–O7); QA begins (F4) |
| Jan 25 – Feb 5 | QA (F4); translations checked (F3); privacy notes (F2); App Store text and screenshots (F5) |
| Feb 8 | Submit 1.1.0 (F6) |

**Where it stands (Dec 11):** all the work above is built and on `main`, ahead of the
weeks planned for it. What's left is F3 (translations checked), F4 (QA on device), F5
(screenshots and recordings) and F6 (submit).

**What's new (draft, for the App Store; revised Dec 11 to what's built):**

- New: read your saved articles offline, on a train or a plane, in a clean Reader. Add
  highlights there, tap one to jump to it, and see them in Safari once you're online.
- The Reader is made for papers too: formulas, numbered equations and tables laid out
  cleanly at any text size, and how much is left to read. On the Mac it opens in its own
  window you can resize or make full screen.
- Saved PDFs open offline too.
- Settings › Offline Copies: see what each copy takes, and delete the ones you don't need.
- Pin what matters to the top of Later.
- The Safari extension saves highlights and pages more reliably, and the share sheet
  always saves the page you're on.
- Book scans read more accurately, and every page is kept and searchable. New: export
  their text as a clean PDF or Markdown, or copy it.
- Search finds Chinese and Japanese words in the middle of a sentence, and papers by
  their authors, journal and keywords.
- Saved papers show their authors, journal and abstract, from more publishers (ACM,
  IEEE, Springer, Nature, ScienceDirect and others), and their keywords: tap one to find
  everything else saved on it.
- A redesigned Screenshots search.
- Price comparison reads better: each shop on its own row, with how much more it costs.
- Variants chosen in the Amazon and Sephora apps are saved with their own price, a
  product's style, size or shade is shown with it, and more shops show their pictures.
- Next Actions shows each item and its time at a glance.
- Quiet hours and the Weekly Review can start at any minute.
- New in Pro: saved articles kept up to date, and kept in iCloud on all your devices.
- New in Pro: know when a sold-out product is back in stock.
- New in Pro: a Watching widget for your Home and Lock Screen, with today's prices.

Not in this draft: first-page guessing for papers (A3, deferred to 1.2) and the Redeem
Code button, dropped (§5.2).

Pro features are labelled Pro in the listing, as always: saving more than one page per
scan, price comparison, the price watch, back-in-stock alerts, the Watching widget, and
automatic updates and iCloud copies of saved articles.

## 8. Decisions (made Dec 6 and 7)

1. **Work release: 1.2.** The AI-sessions "Work" release (the Friday Recap) moves from 1.1 to
   1.2, and its follow-ups from 1.2 to 1.3. `prd.md`, `product_strategy.md` and
   `ai_sessions_spec.md` are updated.
2. **Reading PDF export: Free**, for the pages a scan saved. Saving whole scans stays Pro.
3. **Crossref: yes.** Only a paper's DOI is sent, and the privacy notes say so (F2).
4. **No 1.0.3.** The quick fixes ship in 1.1.0.
5. **Compare polish:** as the Dec 6 handoff lists it (§5.4).
6. **New price-watch features:** back-in-stock alerts (E6) and the Watching widget (E7)
   are in 1.1.0, both Pro with the price watch. Price protection after purchase is
   planned for 1.2 (§1, PRD M10).

**Made Dec 7, for offline reading (§5.13):**
7. **Reading is Free:** reading copies, the Reader, highlights in it, Refresh Copy. Pro adds
   automatic updates and iCloud copies. PRD P3 and P4 are updated.
8. **All of it in 1.1.0** (O1–O7): the submission moves to about Feb 8.
9. **Updates:** Weekly, Monthly (the default) or Never; no Daily.

## 9. Known limitations

1. **Charts a page draws itself may be missing from its reading copy** (decided Dec 15).
   Some articles draw their charts with their own scripts, often only as each is scrolled
   into view (Apple Machine Learning Research's posts). The Reader never runs a page's
   scripts, so such a chart is in the copy only if Safari had drawn it: when the page was
   saved from Safari, or scrolled through in Safari after saving (G47, G50). Otherwise the
   Reader shows the chart's text description in its place; Open Page shows the chart. Charts
   that are image files, as on most sites, aren't affected. On the Mac this needs the
   Laterwise toolbar button or a highlight: Safari's own Share there hands over the page's
   link alone (no Mac log has ever had a line from the share sheet's page script, where every
   iPhone one has), so Laterwise downloads the page and gets only its picture files. On
   iPhone and iPad, Share carries the page as Safari shows it, charts included. Planned for
   1.2: `release_1.2.0_drawn_figures.md`.

