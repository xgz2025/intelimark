# 1.2 plan: charts a page draws, in reading copies

Planned Dec 15, after the 1.1.0 figure fixes (G46–G50 in `release_1.1.0.md`). Decided then:
not in 1.1.0, because its main risk can only be found on devices and most articles aren't
affected; 1.1.0 ships with the limitation documented (`release_1.1.0.md` §9).

Status: **planned, not started.**

## 1. The problem

Some articles show charts the page draws itself with its own scripts, as SVG or canvas,
often only when each is scrolled into view (Apple Machine Learning Research's posts draw
theirs with visx). The page Laterwise downloads holds only each figure's frame and its text
description, so the Reader shows the description where the chart should be.

What 1.1.0 does about it:
- **Drawn charts are kept as pictures** when Safari sends the page (the toolbar button, a
  highlight, the share sheet), but only charts the page had drawn by then (G47).
- **The copy is updated** when a saved page draws more charts after it was saved, while it's
  open in Safari (G50).

So it still depends on when and how the page was saved: a page saved before its charts were
drawn and never scrolled through, one saved by link from another app or device, or one
whose copy is made again (Refresh Copy, Update Saved Copies) has the descriptions only.

The Reader itself never runs a page's scripts, and won't: a saved page can't reach the app,
opening a copy contacts no site, and copies work offline (`release_1.1.0.md` §5.13).

## 2. The plan: draw the page once, while making its copy

When a copy has a figure that should hold a picture and doesn't, Laterwise opens the page
itself in a hidden web view, lets it draw, and keeps each chart as a picture:

1. **When.** Only for a copy with an empty figure: a `<figure>`, or a frame named like a
   chart or figure, with a caption or a text description but no picture, SVG, canvas or
   table. Most articles have none and never get here.
2. **The view.** A `WKWebView` with a non-persistent data store: no cookies, no history, no
   shared storage; media, downloads, pop-ups and new windows refused; never shown.
3. **Drawing.** Load the page; wait for it to settle (load event, then quiet for a moment);
   scroll through it a screen at a time, pausing for charts drawn on scroll; then run the
   same capture as the Safari extension (`laterwiseDrawnFigures` in `content.js` and
   `PageCapture.js`) and take its page.
4. **The copy.** Made from that page as from Safari's (G47): drawn charts become pictures in
   the copy's folder. Text the page fetched or the article as downloaded wins where they
   differ (`isSamePage`, `looksIncomplete`).
5. **Limits.** About 15 seconds a page, one page at a time, only while Laterwise is open;
   12 charts and 700 KB of them, as now. A page that doesn't draw in time keeps the copy it
   has: never worse than today.
6. **Again later.** Refresh Copy and Update Saved Copies use it too, so an updated copy keeps
   its charts.

## 3. Risks, to settle first on devices

- **A hidden web view may not draw.** iOS and macOS can slow or stop the scripts, timers and
  "scrolled into view" notices of a web view that isn't on screen. Prototype first, on an
  iPhone, an iPad and a Mac: whether the view must be in a window (an off-screen one, or one
  pixel, fully transparent) and whether charts drawn on scroll appear. If it can't be made
  reliable, stop here; 1.1.0's behaviour stays.
- **The site's scripts run once.** The site and its trackers see one visit, without the
  person's cookies. Only for pages with empty figures; said in the privacy notes ("to keep a
  chart a page draws itself, Laterwise opens that page once, privately").
- **Time, memory, battery.** One web view at a time, closed after each page; not in
  background tasks.
- **Pages that need signing in** can't be opened privately; Safari's copy (G47, G50) still
  covers them.

## 4. Jobs

| # | Job | Size |
|---|-----|------|
| R1 | Prototype the hidden view on iPhone, iPad and Mac (the go/no-go for the rest) | S |
| R2 | Empty-figure check on a copy, with tests from real markup (Apple ML research) | S |
| R3 | `PageRenderer`: load, settle, scroll, capture, time limit, private store | M |
| R4 | `ReadingCopyMaker`: use it for new copies, Refresh Copy and updates; debug log line | S |
| R5 | Privacy notes and the website's privacy page | XS |
| R6 | Device QA: the Apple ML research posts, a canvas chart, a page with none | S |
