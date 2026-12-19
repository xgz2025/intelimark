# App Store pages for 1.1.0

The plan for Laterwise's App Store presence with 1.1.0: what people see in search
results, the default product page, the custom product pages (CPPs), the preview video,
and what to fix in the captures before upload. The metadata itself (name, subtitle,
keywords, promotional text, description, What's New) is in `scripts/app_store/meta.py`
and `Docs/app_store_listing.md`; this file explains the choices and plans the visuals.

Captures: `xgz2025/Laterwise_screenshots`, folders `v1_1_0` (iPhone, iPhone_Duo, iPad,
Mac). Ads data: `Docs/marketing_status.md`.

## 1. Who we're competing with, and how we win

US store, December 2026.

| App | Subtitle | Rating | What it leads with |
|---|---|---|---|
| Instapaper | (none) | 4.6 (3.5k) | the name; reading list, highlights, TTS |
| GoodLinks | Save Links & Bookmark Manager | 4.7 (652) | paid up front ($9.99), a Mac-class reader |
| Readwise Reader | All your reading in one place | 4.6 (606) | everything (RSS, PDFs, email), for power users, subscription only |
| Matter | Save Articles, Text to Speech | 4.6 (1.3k) | listening |
| Flyleaf | Save articles to read offline | 4.9 (95) | offline |
| Readit | Save links in your Pocket | 4.7 (42) | a Pocket replacement |
| Later | Save links for offline reading | 4.6 (174) | offline, highlights in five colours, Markdown export, "No account. No ads." |
| vFlat Scan | Scan Books Flat — No Cutting | 4.8 (6.4k) | book scanning |
| Keepa | Amazon price history & alerts | 4.8 (1.6k) | Amazon only |
| idealo | The best deals in your pocket | 4.7 (578) | a price-comparison catalogue |
| BuyVia | Best Deal, Promo Code, Compare | 4.6 (1.9k) | deals and coupons |
| **Laterwise (1.0.2, live)** | Bookmarks, articles & prices | **no ratings** | price comparison (first screenshot) |

**What isn't unique any more:** offline reading, "no account, no ads", five highlight
colours and Markdown export are all on Later's and Flyleaf's pages. Leading with them
alone makes Laterwise look like one more of the same, with no ratings.

**What only Laterwise has** (the combination; check each claim before using it):
1. **Highlights in two places:** make one in Safari or in the Reader, and it's in both,
   on the live page and in the offline copy (on the page in Safari: Pro).
2. **A Reader made for papers:** formulas, numbered equations, figures and tables at
   any text size. No read-later competitor shows this.
3. **Book pages into clean PDF or Markdown,** in the same app as your articles.
4. **It tells you when it matters:** price drops and back-in-stock from any shop (not
   only Amazon), reading reminders, a Weekly Review (alerts: Pro).
5. **Private by design:** no account, no server; everything stays on the device and in
   the user's own iCloud. **A lifetime purchase** as well as monthly and yearly.

**Positioning line (all pages):** *The read-later app that works offline, and keeps
your highlights.* Everything else is "and also", never the lead, except on the price
and book-scan CPPs, where the visitor came for that.

**Why reading leads the default page:** Apple Ads showed reading searches took 75% of
spend and "read later" was the only exact term that installed; price terms have search
popularity 1 of 5 in the US. The live default page leads with price comparison, so a
reading searcher sees a shopping app. 1.1.0 fixes that mismatch.

## 2. The metadata (summary)

| | Name (30) | Subtitle (30) |
|---|---|---|
| English | Laterwise: Read Later Offline | Highlights & price drop alerts |
| 简体中文 | 留一手：稍后阅读·离线·高亮 | 降价提醒、补货通知、书页扫描 |
| 繁體中文 | 留一手：稍後閱讀·離線·重點標記 | 降價提醒、補貨通知、書頁掃描 |
| 日本語 | あとで使う：あとで読む・オフライン | ハイライト・値下がり・再入荷通知 |
| Deutsch | Laterwise: Später lesen | Offline, Markieren, Preisalarm |
| Français | (unchanged) | Hors ligne, surlignage, prix |
| Español | (unchanged) | Offline, resaltar y precios |

- **Name and subtitle answer the search:** "read later" + "offline" in the name are the
  words people type and the strongest single reason to choose; the subtitle adds the
  two reasons nobody else in the category has together.
- **Keywords never repeat a word from the name or subtitle,** and name no other
  company (Guideline 2.3.7). They cover papers, PDF, scan, book, Markdown, restock,
  compare, wishlist, bookmark.
- **Promotional text** leads with "New:" and the three 1.1.0 headlines. It can change
  any time without a review, so use it for seasonal pushes (exams: "scan textbook
  pages into Markdown"; Black Friday: "know when it drops").
- **Description:** the first two sentences (the only ones visible before "more") say
  what it is and the three jobs. Every Pro feature is marked Pro, and Free's limit
  (3 highlights per page) is stated.
- Full text, per language and platform, with character counts:
  `Docs/app_store_listing.md`.

**Category (decided December 16): Productivity, with Utilities as secondary.**
Laterwise has been in Utilities. Its reading competitors are in News (Instapaper),
Productivity (GoodLinks, Readwise) and Books. What moving gains, and what it doesn't:
- **More relevant traffic:** Productivity is where people browse for read-later,
  note-taking and scanning apps, and its "You might also like" lists put Laterwise next to
  those apps rather than next to calculators and VPNs.
- **Not an easier chart:** Productivity is more crowded than Utilities, so a top-200
  place is harder. With no ratings yet, charts aren't where installs come from anyway;
  search and Apple Ads are, and the category doesn't change search ranking.
- **The Mac app already says Productivity** (`LSApplicationCategoryType` in
  `App/macOS/Info.plist`), so nothing changes in the build.

**To change it:** App Store Connect › the app › App Information › Category: Primary
Productivity, Secondary Utilities. It saves for the app as a whole, and goes live with
the next approved version (1.1.0). It can be changed back later with any update.

**Seller name** "高亮 罗" shows on every store. It can only change by enrolling as an
organization. Not urgent, but on English stores a Latin name reads more trustworthy.

## 3. Search results: the first two seconds

In search, people see the icon, name, subtitle, rating and the **first three portrait
screenshots** (or the preview video, which then takes the first slot). They decide in
one to two seconds, mostly without sound. So the first three images work as one strip:

1. **What's different:** everything Laterwise brings back, as its own notifications on
   one Lock Screen: a paper to read, a price drop, a restock, a flight, the Weekly
   Review. No single competitor covers more than one of these.
2. **Highlight once, find it everywhere:** the same highlight in Safari and the Reader.
3. **No signal? Still reading:** the offline Reader, ✈ visible.

With a preview (the offline Reader in motion), search shows the preview and shots 1–2,
so the Reader is never shown twice in a row. (Updated 19 Dec for 1.1.1, see §13.)

Rules for these three:
- **One idea per image, five words or fewer** in the headline, readable at search-result
  size (about a quarter of full size). Test by viewing the strip at 25%.
- **The same caption band, colour and type on all three,** so they read as one story.
- **Show the result, not the steps:** a finished highlight, a notification, a PDF. No
  share sheets, no settings, no empty states.
- **No rating or award badges** until there are real ones. Never invent them.
- **Pro label** on any image whose feature is Pro.

## 4. Default product page (iPhone, all languages)

Up to 10 screenshots; the first three carry the decision, the rest answer follow-up
questions in the order people ask them ("Can I read papers?", "What else?", "Is it
private?").

| # | Headline / subline (English) | Source (English iPhone) | Status |
|---|---|---|---|
| 1 | **Save anything. Back when it matters.** / Articles, deals (Pro), trips, book pages. No account. | drawn: five Laterwise notifications on a Lock Screen, in each language's own wording | Ready (1.1.1). |
| 2 | **Highlight once. Find it everywhere.** / In the Reader, and on the page in Safari (Pro). | `highlight_safari_en_clean.PNG` + a Reader highlight, side by side | Ready (no author shown). The item view (`highlight_with_math_formula_en`) shows the author: don't use it. |
| 3 | **No signal? Still reading.** / Saved articles open offline, ad-free. | `reader_offline_en_clean.PNG` (Kyoto, sepia, ✈) | Ready. |
| 4 | **Made for papers.** / Formulas, equations and figures at any size. | `reader_math_formulas_and_figure_en_clean.PNG` | Ready (no author shown). |
| 5 | **Book pages → clean PDF or Markdown.** / Searchable text, ready for your notes. | `bookscan_pdf_en.PNG`, `booscan_markdown en.PNG` | Ready (*Walden*). |
| 6 | **Know when it's cheaper. Or back.** / Price drop and back-in-stock alerts (Pro). | `price_chart_drop_$300_en_clean.PNG` + `in_stock_notification_en.png` | Ready. The chart's $849.99 full price matches the notification. |
| 7 | **Same product, every shop.** / Cheapest first (Pro). | `price_comparing_en.PNG` | Ready. |
| 8 | **Today's prices at a glance.** / The Watching widget (Pro). | `price_watch_widget_en_watching.png` composed on a plain background | Done. |
| 9 | **Yours alone.** / No account, no servers, iCloud sync. Also on iPad and Mac. | new: Later list + Mac window | New capture. |

**iPad:** same order, from `ipad/*/v1_1_0`. `Reader_Offline_En.png` and the highlight
shots are good; `Wathching_Widget_En.png` is mostly empty and blurred, so leave it out.
**Mac:** 1 offline Reader (`macOS_reader_offline.png`), 2 highlight in Safari
(`macOS_Safari_set_highlight.png`), 3 Reader with formula
(`mac_highlight_math_formula_clean.png`, without the author), 4 price comparison,
5 price tracker. The Mac's own pitch: the Reader in its own window and full screen.

### Captions in every language (default page, shots 1–10, before 1.1.1)

Keep the English meaning; each is written for its language, not word for word. "Pro"
stays "Pro" in all languages.

| # | 简体中文 | 繁體中文 | 日本語 |
|---|---|---|---|
| 1 | 稍后阅读，离线也能读 / 干净无广告的阅读器，无需账号 | 稍後閱讀，離線也能讀 / 乾淨無廣告的閱讀器，無需帳號 | あとで読む。オフラインでも。/ 広告なしのリーダー。アカウント不要 |
| 2 | 划一次重点，处处都在 / 阅读器里，也在 Safari 页面上（Pro） | 標記一次，處處都在 / 閱讀器裡，也在 Safari 頁面上（Pro） | 一度のハイライトを、どこでも / リーダーにも Safari のページにも（Pro） |
| 3 | 还能：降价、补货、书页扫描 / 提醒需 Pro | 還能：降價、補貨、書頁掃描 / 提醒需 Pro | さらに：値下がり・再入荷・本のスキャン / 通知は Pro |
| 4 | 论文也好读 / 公式、编号公式与图表，任意字号 | 論文也好讀 / 公式、編號公式與圖表，任意字級 | 論文も読みやすく / 数式・番号付きの式・図をどのサイズでも |
| 5 | 书页变成干净的 PDF 或 Markdown / 文字可搜索，直接进笔记 | 書頁變成乾淨的 PDF 或 Markdown / 文字可搜尋，直接進筆記 | 本のページをきれいな PDF や Markdown に / 検索できるテキストをメモへ |
| 6 | 降价或补货，第一时间知道 / 降价与到货提醒（Pro） | 降價或補貨，第一時間知道 / 降價與到貨提醒（Pro） | 値下がりも再入荷も、すぐわかる / 値下がり・再入荷通知（Pro） |
| 7 | 同一商品，各家比价 / 最便宜的排在最前（Pro） | 同一商品，各家比價 / 最便宜的排最前（Pro） | 同じ商品を、ショップごとに比較 / いちばん安い順（Pro） |
| 8 | 今天的价格，一眼看到 / “追踪中”小组件（Pro） | 今天的價格，一眼看到 / 「追蹤中」小工具（Pro） | 今日の価格がひと目で / 「チェック中」ウィジェット（Pro） |
| 9 | 该用的时候，它会回来 / 提醒与每周回顾 | 該用的時候，它會回來 / 提醒與每週回顧 | 必要なときに、戻ってくる / リマインダーと週次レビュー |
| 10 | 只属于你 / 无账号、无服务器，iCloud 同步。iPad 与 Mac 可用 | 只屬於你 / 無帳號、無伺服器，iCloud 同步。iPad 與 Mac 可用 | あなただけのもの / アカウントもサーバーもなし。iCloud で同期、iPad・Mac にも |

| # | Deutsch | Français | Español |
|---|---|---|---|
| 1 | Später lesen. Auch offline. / Klarer Reader ohne Werbung. Ohne Konto. | Lire plus tard. Même hors ligne. / Un lecteur épuré, sans pub ni compte. | Leer después. Incluso sin conexión. / Lector limpio, sin anuncios ni cuenta. |
| 2 | Einmal markieren. Überall finden. / Im Reader und auf der Seite in Safari (Pro). | Surlignez une fois, retrouvez partout. / Dans le lecteur et sur la page dans Safari (Pro). | Resalta una vez. Encuéntralo siempre. / En el lector y en la página en Safari (Pro). |
| 3 | Dazu: Preise, Verfügbarkeit, Buchseiten. / Alarme mit Pro. | Et aussi : prix, retours en stock, livres. / Alertes avec Pro. | Y además: precios, reposiciones, libros. / Alertas con Pro. |
| 4 | Gemacht für Papers. / Formeln, Gleichungen und Abbildungen in jeder Größe. | Fait pour les articles scientifiques. / Formules, équations et figures, à toute taille. | Hecho para papers. / Fórmulas, ecuaciones y figuras a cualquier tamaño. |
| 5 | Buchseiten als PDF oder Markdown. / Durchsuchbarer Text für deine Notizen. | Pages de livre en PDF ou Markdown. / Un texte cherchable pour vos notes. | Páginas de libro en PDF o Markdown. / Texto buscable para tus notas. |
| 6 | Wissen, wenn's günstiger wird. Oder wieder da ist. / Preis- und Verfügbarkeitsalarm (Pro). | Sachez quand le prix baisse. Ou quand ça revient. / Alertes prix et stock (Pro). | Sabrás cuándo baja. O cuándo vuelve. / Alertas de precio y stock (Pro). |
| 7 | Ein Produkt, alle Shops. / Günstigster zuerst (Pro). | Un produit, toutes les boutiques. / Le moins cher en premier (Pro). | Un producto, todas las tiendas. / El más barato primero (Pro). |
| 8 | Heutige Preise auf einen Blick. / Das Widget „Beobachtet“ (Pro). | Les prix du jour d'un coup d'œil. / Le widget Suivi (Pro). | Los precios de hoy de un vistazo. / El widget En seguimiento (Pro). |
| 9 | Kommt wieder, wenn's zählt. / Erinnerungen und Wochenrückblick. | Revient au bon moment. / Rappels et revue hebdomadaire. | Vuelve cuando importa. / Recordatorios y revisión semanal. |
| 10 | Nur deins. / Kein Konto, keine Server, Sync über iCloud. Auch für iPad und Mac. | Rien qu'à vous. / Ni compte ni serveur, synchro iCloud. Aussi sur iPad et Mac. | Solo tuyo. / Sin cuenta ni servidores, sincroniza con iCloud. También en iPad y Mac. |

The widget's and Weekly Review's names above are the app's own strings in each
language (`Localizable.xcstrings`), so captions and app match.

## 5. Custom product pages

Each CPP gets its own first three screenshots and promotional text, and is linked to
the Apple Ads ad group whose keywords it answers. Keep shots 4+ from the default page
so every page still shows the whole app (yes to your idea of two closing shots that
show everything else; the first shots stay focused).

| CPP | For searches like | Shots 1–3 | Then |
|---|---|---|---|
| **Read later** (`ppid 9c3d4a3e…`) | read later, save articles, offline reader | 1 offline Reader · 2 highlight in two places · 3 papers and formulas | book scan, reminders, privacy, "also: prices" |
| **Price tracker** (`227a9309…`) | price tracker, price drop alert, back in stock | 1 "Back in stock" and "Price drop" notifications, large, with the Watching widget (Pro) · 2 price chart · 3 save from any shop | compare, any shop, "also: read later offline" |
| **Compare prices** (`8a33e062…`) | compare prices, price comparison | 1 comparison, cheapest first (Pro) · 2 save from any shop · 3 price drop and back-in-stock notifications with the Watching widget | widget, read later |
| **Book scan (new)** | book scanner, scan book to pdf, book to markdown | 1 a book page → clean PDF · 2 the same page as Markdown · 3 searchable text and highlights | read later offline, papers |
| **Trips** (`05c5045e…`) | trip planner, itinerary | unchanged; lowest priority | — |

**Promotional text per CPP:** in all seven languages in `scripts/app_store/meta.py`
(`CPP`), checked against the 170-character limit, and listed for pasting in
`Docs/app_store_listing.md` › Custom product pages. English:
- Read later: "Read later, even offline: save any article, paper or PDF and read it in a clean, ad-free Reader. Highlight as you read, and find every highlight again."
- Price tracker: "Save a product from any shop. With Pro, Laterwise tells you when its price drops or it's back in stock, and the Watching widget shows today's prices."
- Compare prices: "Save the same product from several shops. With Pro, see them side by side, cheapest first, and get an alert when a price drops or it's back in stock."
- Book scan: "Scan book pages into a clean PDF or Markdown, with text you can search, highlight and copy into your notes. Several pages per scan with Pro."
- Trips: "Save tickets and itineraries from any app. Laterwise turns them into trips with dates and destinations, and reminds you before you go."

**Add the Book scan page: yes.** "book scanner", "scan book to pdf" and "book to
markdown" are searches none of the other pages answers, and its first shots (a page →
PDF → Markdown → searchable text) would be buried at 5 of 10 on the default page. It costs
one more page and ad group; App Store Connect allows up to 70.


**Book scan CPP's honest limit:** vFlat flattens curved pages and has 6.4k ratings. Don't
claim better scanning; claim what vFlat doesn't do: your book pages, articles and papers
in one library, with Markdown export.

## 6. Preview video

**Do people watch it?** In search results the preview plays muted, automatically, in
the first slot, so its first two seconds behave like screenshot 1. On the product page
most people swipe the screenshots and few watch to the end. So: make the first two
seconds a still-readable payoff, and put the story after.

**One preview per page, iPhone first** (the most views); iPad and Mac later if time allows.

| Time | Shows | Burned-in caption |
|---|---|---|
| 0–2 s | Airplane Mode on → the Reader opens on the Kyoto article, a highlight visible | **Read later. Even offline.** |
| 2–7 s | In Safari, select a passage → colour → it's saved | Highlight in Safari (Pro) |
| 7–11 s | Open the item → Read → the same highlight in the Reader → Open Page | …and find it in the Reader |
| 11–15 s | A paper in the Reader: a formula and a figure, text size up | Made for papers |
| 15–20 s | Lock Screen: "Back in stock" and "Price drop" notifications → the chart | Know when it's cheaper (Pro) |
| 20–26 s | Scan a book page → clean PDF → Markdown | Book pages → PDF or Markdown |
| 26–30 s | End card: icon, name, "Read later. Even offline." | — |

**Specs:** 15–30 s, 30 fps, H.264/ProRes; iPhone 6.9" portrait **886×1920**, iPad 13"
**1200×1600**; Mac 1920×1080. The raw recordings (1206×2622, 2064×2752, 2852×2006) must
be scaled and cut; most are 18–87 s.

**Rules (Guideline 2.3.4):** only the app's own screens; Safari is fine as the place the
extension works, but no other apps (Best Buy, Amazon, Control Center at the end of
`book_scan_en.mov`). Captions on screen, because it plays muted. Pick a **poster frame**
that works as a screenshot (the 0–2 s frame), since it's what shows when autoplay is off.

**CPP previews:** Price tracker can open on the notification (0–2 s) and Book scan on the
PDF result; reuse the same shots otherwise.

## 7. Fix before upload (compliance and fact check)

Status after review with you (December 16). Edited images are on the
`claude/v1-1-0-store-edits` branch of the screenshots repo, next to the originals.

**Decided:**
1. **Book scans:** done. Every language's shots and recordings now scan *Walden*
   ("The Bean-Field", pp. 186–187), which is public domain; the Mac sidebar's group says
   *Walden* in `saved_article_detail_clean.png`.
2. **Other sites' articles** (the pizza blog, National Geographic): kept. They appear
   only as titles and short summaries in the Later list, which is low risk.
3. **Apple content** (Apple Newsroom, AirPods, Apple Watch): kept. 1.0 was approved with
   Apple Watch in the comparison and tracker shots.
4. **Prices:** consistent. $849.99 is the full price, $449.99 the earlier sale price and
   $149.99 the current one. Captions that mention a drop should use the same pair as the
   notification ($449.99 → $149.99).
5. **Status bars:** done. 29 iPhone shots (`*_clean.PNG`): a charging battery is now a
   full one, and the carrier name is gone from the lock screens.
6. **The widget shot:** done. `price_watch_widget_en_watching.png` is the Watching widget
   on its own (1126×570), for composing into the marketing screenshot. That size can't be
   uploaded as a screenshot by itself.
7. **Back in stock in every language:** done. `in_stock_notification_<lang>.png` in each
   language's iPhone folder (Spanish in a new `iPhone/Spanish/v1_1_0`). Each is made from
   the Traditional Chinese capture, with the app's own notification wording and that
   language's lock-screen date, "Notification Center" and time.

**Still open:**
- **The researcher's name on the Mac:** done in all three Mac shots that showed it
  (`*_clean.png`): no author in the byline, no Author row, no email or affiliation.
  On iPhone, don't use the item views that show the Author row
  (`highlight_with_math_formula_en`, `hightlight_add_nodes_en`, `article_detail_*`,
  `highlight_jp`, `highlight_de`) or `reader_fr.PNG` (the paper's author and email).
- **The Cheirosa price:** the widget shows $39.00 (↑ $9.75) and the back-in-stock
  notification $31.20. Where the two share a screenshot (the alerts shots), the widget
  is shown without its Cheirosa row, so the prices never contradict each other.
- **Notifications are legible:** the alerts shots (default 3, price tracker 1, compare
  prices 3) show the price-drop and back-in-stock notifications enlarged from their lock
  screens, in each language's own capture (`price_drop_<lang>.png`, localized from the
  English one by `scripts/app_store/localize_price_drop.py`).
- **Pro labels** on every caption whose feature is Pro (Safari highlights, alerts, back
  in stock, widget, compare, multi-page scans).
- **Retailer names** (Amazon, Target, Best Buy, Fnac, Darty, Sephora) may appear in the
  app's own screens, but never in captions, keywords or a page's headline.
- **iPhone_Duo (2852×2006):** check App Store Connect has a display size for it before
  preparing a set.

**Missing captures:**
- **Spanish:** only the back-in-stock image and the widget. The generated Spanish set
  puts Spanish captions over the English screens, as 1.0's did for German, French and
  Spanish; that converts better than an all-English page. Spanish captures would be
  better still.
- **Traditional Chinese iPhone** is in `iPhone/Traditional_Chinese/v_1_1_0` (note the
  folder name); iPad Chinese falls back to English. German iPad captures are in
  `ipad/German` (no `v1_1_0` folder).

## 8. Accessibility

- **Caption contrast** of at least 4.5:1 against the band, and a type size readable at
  25% scale. The pink caption style on the live page is lighter than that; check it.
- **Never colour alone:** price changes carry ↓ / ↑ and the word, not only red/green
  (the app does this; keep it in the captions too).
- **Captions in the video** for everything that matters, since it plays muted.
- **One dark-mode shot** (shot 9 or 10), for people who use Dark Mode for comfort.
- **Accessibility Nutrition Labels** in App Store Connect: declare only what's tested on
  device: VoiceOver (the Reader's bars were fixed for VoiceOver in 1.1.0), Larger Text,
  Dark Interface, Sufficient Contrast, Reduced Motion. Leave out any you haven't tested.

## 9. Experiments and what to measure

**Product Page Optimization (default page):** one test at a time, first screenshot only,
7–14 days or until App Store Connect shows 90% confidence.
1. Shot 1 = offline Reader (A) vs. highlight in two places (B).
2. Then: caption "Read later. Even offline." vs. "Your reading, offline. Your highlights, everywhere."
3. Then: video first vs. screenshots only.

**Apple Ads mapping:**

| Ad group | Product page |
|---|---|
| Reading (read later, read later app, offline reader) | Read later CPP |
| Price (Discovery broad, price tracker/back in stock) | Price tracker CPP |
| Compare (compare prices) | Compare prices CPP |
| Book scan (new: book scanner, scan book to pdf, book to markdown) | Book scan CPP |
| Trips | paused |

**Read the numbers per page:** tap-through rate (search → page) and conversion rate
(page → install). Set a baseline from the first two weeks of 1.1.0. As a rough guide,
category conversion on a well-matched CPP is 30–60% from Apple Ads taps; below 20% means
the first shots don't match the search.

## 10. Ratings

No ratings is the largest single barrier: every competitor shows 4.6–4.9 with hundreds
to thousands of reviews.
- The in-app prompt asks at good moments (a highlight saved, a price drop opened,
  a Weekly Review finished). Keep it; Apple limits it to three a year.
- Ask TestFlight testers and friends to rate the App Store version after 1.1.0 is out.
  Never offer anything in return (Guideline 5.6.1), and never show a rating in
  screenshots before there is one.
- Recheck Apple Ads after the first 10–20 ratings: auctions favour apps with ratings.

## 11. Generated assets

Made by `scripts/app_store/compose_1_1.py` and `scripts/app_store/preview_1_1.py` from
the screenshots repo's v1_1_0 captures, and kept in that repo under
`AppStore/v1_1_0/`:

| Folder | What | Upload to |
|---|---|---|
| `default/<lang>/01–10` | The default page's ten, 1290×2796 | Version › iPhone with Dynamic Island (large display), optional |
| `medium/default/<lang>/01–10` | The same ten at 1206×2622 | Version › **iPhone with Dynamic Island (medium display), required** |
| `read_later`, `price_tracker`, `compare_prices`, `book_scan` `/<lang>/` | Each custom page's set, its own first three then the rest of the app, 1290×2796 | Custom Product Pages › the page › large display |
| `medium/<page>/<lang>/` | Each custom page's set at 1206×2622 | Custom Product Pages › the page › **medium display** |
| `iphone_duo_outer/<lang>/NN_*.jpg` (5–6 each) | iPhone Duo outer display (1398×2034): offline Reader, papers, book pages → clean PDF (from 1.1.1), compare, price history (German only), Later list | Version › iPhone Duo outer display |
| `iphone_duo_inner/<lang>/NN_*.jpg` (6 each) | iPhone Duo inner display, landscape (2853×2007): offline Reader, papers, book pages → clean PDF (from 1.1.1), compare, price checks (German: the price chart), Later list | Version › iPhone Duo inner display |
| `preview/preview_iphone_ja.mp4` (22 s), `preview_iphone_zh-Hans.mp4` (23 s), `preview_iphone_zh-Hant.mp4` (22 s), 886×1920, and their posters | The iPhone preview in Japanese, Simplified and Traditional Chinese, from each language's own recordings | That language's version › iPhone › App Preview (first slot). Other languages use the English one |
| `preview/preview_iphone_duo_en.mp4` (19 s, 1920×886, 30 fps, silent stereo) and its poster | The iPhone Duo preview, English, landscape | Version › iPhone Duo › App Preview |
| `search_results/iphone_duo_outer_<lang>.jpg`, `iphone_duo_inner_<lang>.jpg` | How search shows the Duo sets | Nothing: for review |
| `product_page_art/header_duo_<lang>.png`, `search_art_duo_<lang>.png` | The header and search art with Duo screens, same sizes | Only if App Store Connect offers Duo art of its own; otherwise use the iPhone art |
| `search_results/<page>_<lang>.jpg` | How each page looks in search (icon, name, subtitle, first three) | Nothing: for review |
| `product_page_art/header_<lang>.png`, `search_art_<lang>.png` | iOS 27 header (21:9, 3840×1646 PNG) and search image (3:2, 3840×2560 PNG). The phrase and the Reader (with, in the search image, two more phones) are inside Apple's safe area; misted phones (Later list, book scan, paper, compare) fill the sides for atmosphere and may be cropped | Product page art, where App Store Connect offers it |
| `ipad/<lang>/NN_*.jpg` | iPad 13" (2064×2752): offline Reader, highlight, papers, book pages → clean PDF (from 1.1.1), compare, save from any shop, Later list, as captured in each language | Version › iPad 13" Display |
| `ipad/<page>/<lang>/`, `iphone_duo_outer/<page>/<lang>/`, `iphone_duo_inner/<page>/<lang>/` (`<page>`: `read_later`, `price_tracker`, `compare_prices`, `book_scan`; `<lang>`: en, fr, de, ja only) | Each custom page's iPad and iPhone Duo sets, 4–6 shots, each from that language's own captures (a scene a language has no capture of is left out, never borrowed). **Read later:** offline Reader, highlight or papers, book pages → PDF, Later list, compare. **Price tracker:** the price-drop and back-in-stock alerts with the Watching widget, price history (iPad: English; Duo: German), save from any shop, compare, offline, book. **Compare prices:** comparison, save from any shop, alerts, offline, book. **Book scan:** the *Walden* PDF, the Markdown in Files, offline, highlight, papers. The alerts on iPad and Duo are each language's iPhone notifications and Watching widget, enlarged: the new iPad and Duo widget and notification captures show a $34–39 Cheirosa price that contradicts the "back at $31.20" alert, other apps' widgets, and (French iPad) a Japanese notification | Custom Product Pages › the page › iPad 13" Display, iPhone Duo outer and inner displays (en, fr, de, ja) |
| `mac/<lang>/NN_*.jpg` (5 each) | Mac (2880×1800): offline Reader in its own window, highlight in Safari, papers, compare, price history | Version › macOS |
| `preview/preview_iphone_en.mp4` (27 s, 886×1920, 30 fps, silent stereo) and its poster | The iPhone preview, English | Version › iPhone 6.9" › App Preview (first slot) |

**iPhone sizes.** App Store Connect requires the medium Dynamic Island display (1179×2556
or 1206×2622); the large one (1260×2736, 1290×2796 or 1320×2868) is optional. The medium
sets are the large ones scaled to 2622 high and trimmed by two points a side (only
background), so both show the same screens and captions. Upload both: without the large
set, App Store Connect scales the medium one up for the largest iPhones. The Trips page
keeps its current screenshots; check it has a medium-display set too.

**iPhone Duo.** Optional now; Apple says Duo screenshots become required for apps built with
the iOS 27.1 SDK from April 2027, and providing them shows the app as made for iPhone Duo.
The sets come from `iPhone_Duo/*/v1_1_0` (outer captures are portrait, inner ones
landscape). A scene uses the language's own capture, else Simplified Chinese (for
Traditional), else English. Lists and item views that show a paper's author, and Reader
shots of arXiv's numbered lists (doubled numbers until 1.1.1), aren't used. The Duo
preview (`preview_duo_1_1.py`) puts the caption in a panel on the left and the inner
display's recording on the right: offline Reader → highlight in Safari (Pro) → save from
Safari → a paper → compare (Pro) → end card; the arXiv part starts after the paper's
header, which shows its author's email.

**Spec check.** `python3 scripts/app_store/check_assets.py <folder holding v1_1_0>` checks
every set's size per display, JPEG or PNG without transparency, 1–10 per set, and each
preview's size, 15–30 s, H.264, at most 30 fps and a stereo track. All of 1.1.0's assets
pass. It also checks, against Apple's screenshot, app preview and creative-asset
specifications:
- **Previews:** progressive H.264 up to High Profile Level 4.0, near Apple's 10–12 Mbps
  target (all five are encoded at a constant 11 Mbps), and AAC stereo audio at 44.1 kHz.
  The audio is silent: it's encoded at Apple's 256 kbps setting, but silence never fills
  that rate, so the file reports a few kbps. App Store Connect accepts silent tracks.
- **Required sets:** every language has the iPhone medium-display, iPad 13" and Mac sets,
  and every custom page in a language has its medium-display set too.
- **Creative assets:** each header is a 3840×1646 PNG, each search art 3:2 between
  1920×1280 and 3840×2560, none with transparency.

Not checkable by script, so checked by eye: every screenshot shows the app in use (Guideline
2.3.3), features that need Pro say "Pro" (2.3.2), and no other platform, real person's
details, personal groups, prices in creative assets or rating badges appear.

**Header and search art: Apple's creative-asset specs.** Per Apple's specification, the
product page header must be a PNG at 3840×1646 (21:9), and search result art is 3:2,
1920×1280 to 3840×2560, JPEG or PNG; neither may have transparency. Only a centred safe
area is sure to show on every device: 1646×661 at (1097, 493) on the header, 2168×1030 at
(836, 765) on the search art. So the phrase and screens sit inside it, and the rest of the
canvas is background only (a soft gradient and glow). The header carries one idea, the
phrase beside the Reader; the search art adds the three features beside three phones. No
prices, links or rating badges, as Apple's asset guidance asks. A single 16:9 "universal"
asset (5244×2950 PNG) could replace both; it isn't made, since separate art fits each
place better.

**iPad and Mac sets.** Made by the same `compose_1_1.py` from `ipad/*/v1_1_0` and
`Mac/v1_1_0` (German iPad: `ipad/German`). A scene uses the language's own capture, else Simplified Chinese (for
Traditional), else English; a scene with no capture in any of those is left out.
- **iPad, 4 shots** (offline, highlight, compare, save from any shop) in English, both
  Chinese and Spanish; **5** in Japanese and German (add papers) and French (adds the
  Later list). German uses its own captures, except the highlight, which is Safari's page
  and has no app text; its Later list and item view aren't used, since they show the
  paper's author. Chinese and Spanish have no 1.1.0 iPad captures, so their iPad shots
  are English screens under translated captions. Recapture them if you want their own
  language on screen.
- **Mac, 5 shots** in every language (offline Reader in its own window, highlight in
  Safari, papers, compare, price history). Chinese uses the English compare and price
  history; German, French and Spanish the English price history.
- The Mac compare and price-history shots are cropped at the sidebar's edge, because the
  Mac sidebar lists personal groups. Item views with an Author row (Takuo Hamaguchi) are
  not used on either device.

**Preview, in order:** offline Reader (0–3 s, the payoff first) → highlight in Safari
(Pro) → the highlight in the Reader → a paper → price drop, back in stock, compare (Pro)
→ a *Walden* page scanned → end card. Only Laterwise's own screens and its scanner; the
status bar and recording indicator are under the caption band. The share sheets in the
recordings (other apps, a contact's name) are left out. The Japanese and
Chinese previews follow the same order with their own recordings and captions, and end
on the app's name on the Home Screen (あとで使う, 留一手): offline Reader → highlight in
Safari (Pro) → save from Safari (Chinese) → back in stock → compare (Pro; Traditional
Chinese has no compare capture, so it goes without) → a *Walden* page scanned → end card.
They have no highlight in the Reader and no paper: those recordings show arXiv's lists
numbered twice, fixed in 1.1.1. Their arXiv parts start after the paper's header (its
author's email), and their saves after the share sheet (other apps and devices). German,
French and Spanish can be cut the same way from their recordings.

Regenerate with `SCREENSHOTS_DIR` (the screenshots repo) and `CJK_DIR` (Noto Sans SC, TC
and JP, Regular and Bold) set:
`python3 scripts/app_store/compose_1_1.py [lang …]`, `python3 scripts/app_store/preview_1_1.py` and
`python3 scripts/app_store/preview_duo_1_1.py`.

### 11.1 Keywords for each custom page

Each custom page can be assigned keywords from the latest approved version's keyword
list (App Store Connect › Custom Product Pages › the page › Keywords, per language).
For those keywords search shows that page instead of the default page; for every other
search the default page shows. Apple asks that keywords match the page's intent and
that "each keyword combination is unique to a single product page", and says nothing
about which page wins when two share one, so **no keyword is assigned to two pages.**

| Page | en | fr | de | ja |
|---|---|---|---|---|
| Read later | article, reader, paper, bookmark | article, lecteur, favoris, surligner | artikel, reader, lesezeichen, textmarker | 記事, リーダー, 論文, ブックマーク, マーカー, クリップ, 広告なし |
| Price tracker | tracker, restock, wishlist | envies, suivi, alerte, stock | wunschliste, preisverlauf | 価格, セール, ほしいもの |
| Compare prices | compare, deal | comparateur, promo | vergleich, angebot | 比較, 買い物 |
| Book scan | scan, book, markdown, pdf | scan, livre, pdf | scan, buch, pdf | スキャン, 本, Markdown, PDF |
| Trips | (none in the iOS list) | (none) | (none) | 航空券, 旅程 |
| Left to the default page | save | — | — | 保存, リンク, スクショ, メモ |

- **Left to the default page:** general words (save, link, notes) fit no single page,
  and the default page shows the whole app.
- **pdf** goes to Book scan, whose story is the PDF; Read later keeps paper and article.
- **Name and subtitle words** (read later, offline, highlights, price drop alerts) are
  not in the keyword list, so they can't be assigned: those searches show the default
  page, which opens on the offline Reader.
- **French and German, from 1.1.1:** the table uses the 1.1.1 keyword lists. With
  1.1.0 live, French still has signet, enregistrer, lien and markdown, and German
  merkliste and markierung, and neither has the new price words: until 1.1.1 is
  approved, assign only the words both versions share. To make room, 1.1.1 drops
  synonyms (signet beside favoris; markierung beside the subtitle's Markieren), general
  words (enregistrer, lien, merkliste) and, on iOS, French markdown. German
  verfügbar (back in stock) didn't fit; the subtitle's Preisalarm covers alerts.

## 12. 1.1.1: search leads

From 1.1.1 (build 16, G59–G60 in `Docs/release_1.1.0.md`) search reads the whole of each
saved article, not only the start of the page Safari shared. That answers the
commonest pain of saving links: the title and the link are forgotten, a phrase from
the article isn't. It becomes the first screenshot and the preview's first seconds.

**What it may say.** True: any word of a saved article (its offline copy, up to 400,000
characters, enough for a long paper), notes, highlights, and the text of PDFs,
screenshots and book pages (PDF files and scans saved directly: their first 30,000
characters, so don't say "every word" of them), on the device, free. Not said: that other read-later apps search only titles. Readwise Reader,
GoodLinks and Instapaper (Premium) search article text too. The difference to show is
the range (articles, PDFs, screenshots, book pages in one search) and that it's free and
on the device.

**Shot 1 (default page and Read later page), captions:**

| Language | Headline | Accent | Subline |
|---|---|---|---|
| en | Forgot the title? | Search a word you remember. | Whole saved articles, plus PDFs, screenshots and book pages. |
| zh-Hans | 忘了标题？ | 搜一个记得的词就行 | 已存文章全文、PDF、截图和书页都能搜 |
| zh-Hant | 忘了標題？ | 搜一個記得的詞就行 | 已儲存文章全文、PDF、截圖和書頁都能搜尋 |
| ja | タイトルを忘れても | 覚えている言葉で検索 | 保存した記事の本文、PDF、スクショ、本のページまで |
| de | Titel vergessen? | Such ein Wort, das du noch weißt. | Ganze Artikel, PDFs, Screenshots und Buchseiten. |
| fr | Titre oublié ? | Cherchez un mot dont vous vous souvenez. | Le texte entier des articles, et vos PDF, captures et livres. |
| es | ¿Olvidaste el título? | Busca una palabra que recuerdes. | El texto entero de los artículos, y tus PDF, capturas y libros. |

Once captured, it becomes shot 2 (after the notifications, §13) and the preview's
opening; the offline Reader stays at 3 and highlight moves to 4.

**Captures needed (on 1.1.1, build 16, after its copies are read):**
1. iPhone, each language with its own demo article: the search field with one word
   that appears only far down the article (not in its title or first paragraphs),
   and the result list showing that article first. Keyboard down, so the result shows.
2. iPhone, English, Japanese and Chinese: a 5–8 s screen recording: open search, type
   the word, the article appears, tap it, the offline Reader opens. It replaces the
   preview's first 2 s.
3. Optional: the same search screenshot on iPad and iPhone Duo (en, fr, de, ja), to
   lead those sets as well.

## 13. 1.1.1 product page review (19 Dec)

**What a page must do in the first seconds:** say what Laterwise does that the others
don't. Offline reading, highlights and "no ads" are table stakes: Instapaper, GoodLinks,
Matter and Readwise Reader all say them. What none of them does is bring back *every
kind* of thing you saved at the moment it matters: the paper you meant to read, the
price drop, the restock, the flight, the Weekly Review. So that leads.

**Changes (all seven languages, iPhone large and medium; regenerated by
`compose_1_1.py`):**

| Where | Before | Now | Why |
|---|---|---|---|
| Default shot 1 | Read later. Even offline. | **Save anything. Back when it matters.** Five Laterwise notifications on one Lock Screen (read it, price drop, back in stock, a flight, the Weekly Review), each in that language's own app wording and price format | Shows the range in one glance, and that the app *acts*, not just stores. The app name already says "Read Later Offline", so the old caption repeated it. |
| Default shot 3 (and Read later shot 1) | Read later. Even offline. | **No signal? Still reading.** / Saved articles open offline, ad-free. | A situation people recognise, not a category label. |
| Default order | offline, highlight, also, papers, book, cheaper, compare, widget, comeback, yours | anything, highlight, offline, papers, book, cheaper, compare, widget, yours | "also" and "comeback" are inside the new shot 1. Nine shots, none repeated. |
| Preview opening (en, ja, zh-Hans, zh-Hant) | Read later. / Even offline. | No signal? / Still reading. (電波がなくても読める, 没信号？照样读, 沒訊號？照樣讀) | Same reason. The end card now lists Trips too. |
| Default promotional text | "New: read saved articles offline…" (a feature list) | "Lost a link? Find any saved article by a word inside it. Read offline, ad-free, and highlight. Get alerts when a price drops or it's back in stock (Pro). No account." | Opens on the pain (a lost link) and the 1.1.1 answer. |
| Read later promotional text | Read later, even offline: … | Leads with finding an article by a word inside it | Same. |
| Price tracker promotional text | Save a product from any shop… | "Not just one store: save a product from any shop or app…" | Single-store trackers are the alternative people know. |

Compare prices, Book scan and Trips keep their text: each already opens on its own
promise.

**Feature coverage across the default page:** search (promo text; shot 2 once captured),
the notifications (1), highlights in Safari and Reader (2), offline Reader (3), papers
and formulas (4), book scans to PDF/Markdown (5), price and stock alerts (6), compare
(7), Watching widget (8), privacy and every device (9); trips, reminders and the Weekly
Review are in shot 1. Not shown: screenshot search, Groups, Briefs, Moments. The
description covers them; a page that tries to show all of them shows none well.

**When to change the promotional text:** it goes live as soon as you save it, without
review. The new default and Read later texts promise search inside articles, which only
1.1.1 does, so save them once 1.1.1 is approved. Until then keep the current ones.
