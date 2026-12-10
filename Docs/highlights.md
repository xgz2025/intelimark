# Highlights: several per page

Status: agreed 1 November 2026; built in the steps below.

## Why

Until now each highlight was an item of its own: five passages from one article
were five rows in Later, each with the same title. A reader expects one item
per page that collects its highlights. This also gives Pro something worth
paying for, without making Free worse than it is.

## What the person sees

**Saving.** A highlight on a page that's already in Laterwise joins that item.
That includes a page saved earlier without any highlight. The item comes back to
the top of Later, and back to Later if it was Done. The Save sheet says where the
highlight goes ("Adds to this page's 2 highlights"). The same words saved twice
are kept once. A note typed while saving belongs to that highlight.

**Free and Pro.** Free keeps up to **3 highlights per page** together. A 4th is
still saved, as an item of its own, as before: nothing is lost. The Save sheet
says so beforehand, and the app offers Pro afterwards. Pro keeps any number
together, and adds colours, Copy All (Markdown) and, in step 4, highlights shown
on the page. If Pro ends, nothing is hidden or split up. Only a 4th highlight on a
page saves as its own item again.

**The item.** A **Highlights** section: one card per highlight, in the order they
were saved, each with:
- a colour bar;
- the words;
- its note;
- a menu: **Open at Highlight**, Copy, Edit Note, Colour (Pro), Delete.

After 5 cards: "Show All 12 Highlights". The top button reads:
- **Open at Highlight** with one highlight;
- **Open Page** with several.

Either way the page opens with every highlight marked. A card's Open goes to its
own highlight.

**Later.** The row shows the latest highlight's words and "3 highlights".

**Opening.** One link with a text directive per highlight (`#:~:text=…&text=…`):
- Safari scrolls to the first directive and marks them all.
- The chosen highlight goes first, the others follow.
- The link is kept under 8,000 characters by dropping the oldest highlights.

**Search** finds an item by any of its highlights' words and notes.

**The Reader** (1.1.0, `release_1.1.0.md` §5.13) shows an article's highlights on its
saved copy, opens at one, and adds new ones: words selected there save as a highlight
exactly as Safari's do (same envelope, same limits, colours Pro), so Safari shows them on
the page too. The finding and drawing script is one block shared by `content.js` and
the Reader (`Extensions/Shared/Highlights.js`), kept identical by a test. Where articles
open in the Reader, **Open at Highlight** opens the copy rather than the page.

## Data

- **`highlight` table.** It is in the schema since v1 and has been unused until
  now. Columns:
  - `id`;
  - `itemID` (cascade);
  - `anchor`: `SelectionAnchor` JSON, `.web(textFragmentURL, quote)`;
  - `quote`: the exact words, for search;
  - `color`: nil is the default yellow;
  - `note`;
  - `createdAt`.
- **IDs.** A highlight's ID is the ID of the capture that brought it. The one an
  item was saved with has the item's own ID. That makes ingestion idempotent,
  and the migration's rows are the same on every device.
- **Migration v6:**
  - a row for every item with a web anchor;
  - `item.resurfacedAt` (synced, latest wins);
  - `item.highlightText` (local: the quotes and notes, kept by triggers, indexed
    by `item_fts`).
- **Later's order:** `COALESCE(resurfacedAt, createdAt)` descending.
- **The item's own `anchor` and `text`** stay as they were saved: source facts,
  written once. The highlight rows are what's shown, opened and counted.
- **Sync:** a `Highlight` record type with parent `Item`:
  - `color` and `note` are user columns, where the later edit wins;
  - the rest is written once;
  - a deletion is honoured.

## Where it's decided

- **`Ingestor`** decides, since extensions never open the library. An envelope
  with a selection and a web link looks for the page's item, by link key of its
  link or canonical link, among items not in the Trash. Then, in order:
  - The same words are already there: the item is resurfaced and said to be
    saved already.
  - Pro, or fewer than 3 highlights: a highlight row is added. The envelope's
    intent and reminder go to the item, and its note to the highlight.
  - Otherwise: a new item, as before, reported as `highlightLimit` for the app to
    offer Pro.
  - The app tells the `Ingestor` whether the person has Pro.
- **The Save sheet** reads a per-page highlight count that the app writes into the
  App Group next to `SavedLinks`.
- **AI** reads all of an item's highlights, joined and capped, as its "highlight"
  input. It writes only the derived layer, as always.

## Two devices

- **The same item everywhere.** A new highlight joins the page's **oldest** item, so
  every device picks the same one once both have synced.
- **Items made before they met.** Each device may have saved its own item for the
  page before either had the other's. Once both items are on a device, and the newer
  has rested 10 minutes (so its highlights have arrived too), the newer one's
  highlights join the oldest item and the newer item goes.
  - Every device does the same, under the same IDs (`<highlight>~<item>`), so they
    agree.
  - An item holding anything else of the person's (a note, a title, a reminder, a
    group of theirs, pinned) is left as it is.

## Steps

1. Done. Data, sync, migration, ingest merge, resurfacing; tests.
2. Done. Item detail Highlights section, Later row, open with every highlight,
   note, colour and delete; strings in the six languages.
3. Done:
   - the Save sheet line;
   - the notice after a pass (added, the same words, or kept apart with Upgrade to
     Pro);
   - search across highlights (`highlight_fts`, migration v7);
   - Copy All (Pro);
   - the AI and the item's vector read every highlight with its note. A highlight
     added has the item understood again; a note changed or a highlight deleted
     makes its vector again.
4. Done. On the page (Safari extension, Pro):
   - **Drawn again.** The app keeps each site's highlights in a file in the App Group
     (`HighlightIndex`: `Highlights/<host>.json`, by page link key; none without Pro).
     On load, the content script asks for its page's highlights and draws each in its
     colour. Each is found by its letters (spaces and line breaks aside, so across
     blocks and in any language); where its words appear more than once, the place
     whose letters before and after are most like the ones saved with it is chosen.
     A page that draws its article late is tried again after 2.5 seconds.
   - **Marked.** A selection shows a bar of the five colours under it (not in a
     field being typed in). Tapping one saves the selection as a highlight in that
     colour (`color` on the save, `CaptureEnvelope.highlightColor`) and draws it at
     once. The same words marked again in another colour take that one.
   - Settings › Highlights in Safari › Show Colors When I Select Text (Pro, on by
     default) turns the bar off. Highlights are still drawn on their pages.
   - Free sees neither: the extension's buttons, menu and Share still save
     highlights as before.
