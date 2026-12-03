# Marketing status and handoff (Dec 3, 2026)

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

- Japanese localizations exist for A and B (iPhone only, with keywords 価格, 比較, 買い物 /
  値下げ, セール, ほしいもの).
- The default product page leads with price comparison. Its subtitle is "Price drops, trips,
  highlights".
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

**Plan** (the upload set, `Laterwise_AppleAds_US_bulk.zip`, was sent to me separately):
- 4 campaigns, because Apple Ads budgets are per campaign; each daily budget sits above its
  highest bid:
  - US Reading, ¥25/day: Read later, Bookmarks, Highlighter (test), Competitors → Read later page.
  - US Price, ¥15/day: Price comparison → A, Price tracker → B.
  - US Trips, ¥8/day: Trips (test) → Trips page. Kept apart so the price groups can't spend
    its budget, and so its results read on their own.
  - US Discovery, ¥8/day: the old `laterwise_brand` campaign renamed. Its Keywords and Prices
    groups stay paused; only Search Match (¥5, default page) runs, with its 60 old exact
    negatives plus 29 more: the new keywords, so it leaves them to their groups.
- Exact match throughout, plus broad campaign negatives ("insta" only on Discovery, so it can
  never block "instapaper"). "laterwise" stays negative: no brand bidding for now.
- Turn the ads on now that the pages are approved. Review each ad group after 3 weeks: a tap rate
  under 2% means the ad doesn't match; conversion under 15% means the page loses people.
- **Highlight page:** not now. Real "web highlighter" search volume is tiny. Build one only if
  the Highlighter ad group has a good tap rate but clearly worse conversion than Read later.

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
2. **Apple Ads:** set up the bulk plan (pages approved Dec 3), then read the results with
   me after 3 weeks.
3. **Website:** decide on the PROMO80 PR and the FAQ wording.
