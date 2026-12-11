# Marketing status and handoff (Dec 10, 2026)

Where Laterwise's marketing stands, and what's next, for any new session. Work on **Laterwise** (Japanese あとで使う, Chinese 留一手; code name Nextmark), my
Apple-native "save with purpose" app for iPhone, iPad and Mac. Read `CLAUDE.md` and
`Docs/architecture.md` in `xgz2025/intelimark` before any code change. Ask me before opening
pull requests.

## Repositories and state
- **App:** `xgz2025/intelimark`. v1.0.2 (build 11) is on `main` and released.
  - `claude/promo-videos` holds the promo video scripts (`scripts/promo/`), TikTok/Douyin
    cuts, `Docs/promo_posting_guide.md` and this file; a pull request merges it into `main`.
- **Website:** `xgz2025/veloworkspaces-website`, branch `claude/vibrant-goodall-480fxl`.
  - Commit `ce70628` removes the ended PROMO80 launch offer from `laterwise/index.html`,
    `assets/style.css` and `laterwise/support/index.html`. It's pushed, with no PR yet.
  - Open question: should the support FAQ's "such as PROMO80" become a generic example?
- **Captures:** `xgz2025/laterwise_screenshots` (iPhone, iPad, iPhone Duo, Mac; English,
  Chinese, and Japanese in `iPhone/Japannese/`).
  - The Japanese price tracker recording (`iphone_price_tracker_jp.MP4`) isn't in the repo yet.
- **Not kept:** the previous session's App Store, TikTok and IdeaValu asset scripts and
  outputs lived in its scratchpad only. Everything delivered was sent to me as zips. Rebuild
  from `scripts/app_store/` (compose.py, creative.py, video.py) and `scripts/promo/` when needed.

## Product facts to keep straight
- **Prices:** $3.99 a month; $29.99 a year with a 14-day free trial; $79.99 lifetime.
- **Requirements:** iOS and macOS 26 or later. App Store ID 6822739724.
- **Free:** saving, search, iCloud sync, Weekly Review, Screenshot Rescue, ticket reading,
  3 highlights per page, 3 smart groups.
- **Pro:** Moments (all date reminders, including trip reminders), Auto Price Watch and
  price-drop alerts, price comparison (group prices), unlimited highlights in color on the
  page, Briefs, unlimited smart groups, book scans, add from Later in a group.
  Marketing copy must label these as Pro.
- **Privacy:** no server and no account; data stays on the device and in the user's iCloud.

## App Store custom product pages (all four approved and live, Dec 3)
| Page | First screenshots | Organic keywords |
|---|---|---|
| Read later | save an article → highlights → Weekly Review | manager, save, highlight, pdf, paper |
| Trips | flight → reminders | flight, ticket, itinerary, trip |
| A: Compare prices (replaces the Price page) | compare → save from any shop → alert, then price chart (iPhone #4) | comparison, wishlist |
| B: Price tracker | alert → price chart (enlarged) → compare | tracker, alert, drop |

- Links (`https://apps.apple.com/us/app/laterwise-read-later-remind/id6822739724?ppid=…`):
  - Default page: https://apps.apple.com/app/laterwise-read-later-remind/id6822739724
  - Read later: `ppid=9c3d4a3e-5dcc-4649-8387-bca67e253e48`
  - B: Price tracker: `ppid=227a9309-93bd-4f50-8ed7-baaa12017096`
  - A: Compare prices: `ppid=8a33e062-deba-4401-b107-621d39eaf5f3`
  - Trips: `ppid=05c5045e-1db0-407a-80db-bd37aee07452`
- Japanese localizations exist for A and B (iPhone only, with keywords 価格, 比較, 買い物 /
  値下げ, セール, ほしいもの).
- The default product page leads with price comparison. Its US subtitle was "Price drops,
  trips, highlights" until Nov 22, then "Bookmarks, articles & prices"; from 1.1.0 it's
  "Offline reader & price tracker" (`scripts/app_store/meta.py`).
- Never show the personal "Liar's poker" group or newspaper headlines in captures.

## Apple Ads (US only, account currency RMB)
**Data, Nov 3 – Dec 2:**
- 4,123 impressions, 59 taps (1.4% tap rate), 2 attributed installs (3.4% of taps), ¥597
  spent, ¥299 per install.
- 75% of spend went to reading searches (read later, save articles, bookmarks, instapaper,
  pocket), which landed on the price-first default page. "price comparison" with a matching
  page got a 6.9% tap rate.
- Wasted impressions: "reading list" (book trackers), "save highlights" (Instagram), "save
  tickets" (concert apps).

**Key finding:** the US got 11 downloads from Nov 15 to 28 while the ads ran (2 attributed).
After I paused the ads on Nov 28 there were zero, even with TikTok posts and paid TikTok
promotion. So the ads, through unattributed and later-search downloads, likely drove most of
the 11, not TikTok.

**Live configuration** (resumed Dec 4 from `Laterwise_AppleAds_US_bulk.zip`; Discovery broad
groups added Dec 5 from `Laterwise_AppleAds_Discovery_broad.zip`; both sent to me separately):
- 4 campaigns, because Apple Ads budgets are per campaign; each daily budget sits above its
  highest bid. Total ¥56/day.
  - US Reading, ¥15/day (was ¥25): Read later (¥12), Bookmarks (¥10), Highlighter (test, ¥7),
    Competitors (¥7) → Read later page.
  - US Price, ¥15/day: Price comparison (¥14) → A, Price tracker (¥8) → B.
  - US Trips, ¥8/day: Trips (test, ¥7) → Trips page. Kept apart so the price groups can't
    spend its budget, and so its results read on their own.
  - US Discovery, ¥18/day (was ¥8): the old `laterwise_brand` campaign renamed. Its old
    Keywords and Prices groups stay paused. Three groups run:
    - Search Match (¥5, default page), with its 60 old exact negatives plus 29 more.
    - Broad Reading → Read later page: read later and save articles (¥8), bookmark manager
      and save links (¥7), BROAD.
    - Broad Price → Page B: price tracker, price comparison, price alert (¥7), BROAD.
- The exact groups use exact match only. Search Match runs only in Discovery.
- Campaign negatives:
  - US Reading, US Price, US Trips: the shared broad list (instagram, goodreads, kindle,
    concert, 大麦, 秀动, keepa, camelcamelcamel, pinterest and others).
  - Discovery: the same list plus "insta" (kept off US Reading so it can't block
    "instapaper"), and since Dec 5 the 40 exact keywords of the other campaigns as EXACT
    negatives, so an exact search goes to its exact group and the broad groups only get
    the variants. Also 12 broad negatives against the broad groups' unrelated matches:
    stock(s), crypto, bitcoin, gas, grocery, groceries, insurance, audiobook(s), manga, bible.
  - "laterwise" stays negative: no brand bidding for now.
- Never bid broad again on "reading list", "highlight(s)", "save tickets", "pocket" or
  "instapaper": those produced last month's wasted impressions.

**First 36 hours (Dec 4–5), before the broad groups:** 24 impressions in all (Read later:
"read later" 6, "article saver" 2; Discovery Search Match 16), no installs; most exact keywords
got no impressions. App Store Connect showed 1 US download on the first day with no ad tap, so
organic or a later search. Exact-only volume is too small to judge on, which is why the broad
groups were added.

**Dec 4–11 (with the broad groups from Dec 5):** ¥51 spent, 296 impressions, 6 taps, 2
installs; App Store Connect counted 3 US downloads.
- US Price (12 exact keywords at ¥18) and US Trips (4 at ¥7): 0 impressions. Every US Price
  keyword shows search popularity 1 of 5 in Apple Ads, and Discovery's Search Terms report
  puts every matched search under LOW_VOLUME. So the exact head terms are rare searches in
  the US, and a new app with no ratings rarely qualifies on the few there are. The settings
  (status, country, devices, pages, budgets) were all fine.
- Discovery's broad price groups (¥10–12) did get impressions on related searches: price
  alert 38 (1 install at ¥6.88), price tracker 37, price comparison 27.
- US Reading: only "read later" (30) and "read later app" (8), the words in the app's name.
- Plan: pause US Trips; keep price on broad in Discovery (bids up to about ¥12–14); ship the
  1.1.0 subtitle; ratings from 1.1.0's review prompt are the main lever.

**How to run it:**
- Every 2–3 days, read Discovery's Search Terms report. A term with taps and a fair tap rate
  becomes EXACT in its US group and an exact negative in Discovery; junk becomes a negative
  in Discovery.
- Pause a broad group that spends about ¥60 with a tap rate under 2%. If the broad groups
  still get almost no impressions, compare bids with Apple's suggested ranges.
- Review each ad group after 3 weeks: a tap rate under 2% means the ad doesn't match;
  conversion under 15% means the page loses people. Month-one targets: 4–7% tap rate,
  25–40% conversion, about ¥30 per install.
- Count real cost per install with App Store Connect's US downloads by day and source, not
  only attributed installs.
- **Highlight page:** not now. Real "web highlighter" search volume is tiny. Build one only if
  the Highlighter ad group has a good tap rate but clearly worse conversion than Read later.

**Expanding to other countries (agreed approach):**
1. English Tier 1 first: UK, Canada, Australia, then New Zealand and Ireland. The four English
   pages work as they are (check Apple Ads accepts each page for those countries when
   creating the ad). Start once US Reading and US Price show a tap rate of 3% or more,
   with one multi-country campaign per theme (EN Reading about ¥15/day, EN Price about
   ¥10/day), bids at 60–70% of the US, exact match, and local price negatives (UK: compare
   the market, moneysupermarket, insurance, energy; Australia: grocery, supermarket, petrol,
   fuel; Canada: flipp, gas). Skip Trips. First confirm price reading and Auto Price Watch
   with amazon.co.uk, .ca and .com.au pages and their currencies.
2. Japan next: A and B already have Japanese; add Japanese to the Read later page first, and
   wait for the first ratings (v1.1.0's review prompt).
3. Germany after that: add German to A, B and Read later, with German-interface screenshots.
4. Later: France, Spain, Mexico, Taiwan and Hong Kong. Apple Ads probably doesn't run in
   mainland China; check its country list.
- Never make new pages for a country: add a localization to the existing pages. Ratings are
  per country, so every new country starts with none.

## TikTok and other channels
- The first TikTok account is restricted. A new account gets views, but retention was 33% at
  3 s and 3% at 6 s.
- What worked best: honest founder framing ("solo dev here 👋 I had 4,000 screenshots…"), no
  brand names, Content disclosure "Your brand", posting in English and Japanese.
- TikTok hasn't produced measurable downloads.
- Also set up: X @laterwiseapp and @laterwisejp, MacPip, IdeaValu (Japan).
  - IdeaValu offer code IDEAVALU30 (30% off the first year of the yearly plan): check whether
    it was created in App Store Connect.

## Next jobs
1. **v1.1.0: define, design, implement.** Candidates so far:
   - In-app review prompt (SKStoreReviewController after a good moment: a price drop, a trip
     reminder, the 10th save; never on first launch). This is the biggest conversion lever:
     the app has no ratings.
   - Redeem Code button in the paywall or Settings (offer codes).
   - Compare view UI polish.
   - Japanese price chart date labels are truncated (「11月9…」); use short dates (11/9).
   - Re-check what else the PRD (`Docs/prd.md`) and product strategy list for the next release.
2. **Apple Ads:** read Discovery's Search Terms and every campaign's Keywords report every
   2–3 days and move terms as above; full review per ad group about 3 weeks after Dec 4.
   Then English Tier 1, as above.
3. **Website:** decide on the PROMO80 PR and the FAQ wording.
