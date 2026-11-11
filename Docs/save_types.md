# What people save, and what Laterwise does with each

Laterwise shows a save by **what it is**, not by its file format. Every save gets
one of seven types. Each type has a fixed set of fields, a known source for each
field, a card in lists, a Details section on its screen, and (for some) reminders.
Every save also shows when and how it was saved.

| Type | Card (lists) | Details (item screen) | Reminders |
|---|---|---|---|
| Article | Title · author · summary (a paper: "Ann Lee et al. · arXiv · date", its abstract) | Author, published in, publisher, published or created, DOI; a paper's abstract | Reading reminder (one on Free) |
| Receipt | Merchant · **total** · date on the receipt | Merchant, total, date on receipt | — |
| Show | Show · **date and time** · venue | Starts, doors, venue, seat, booking code | Free, on by default |
| Travel | **Destination** (its title) · departure · flight/train number · From → To | Each leg: departs, arrives, terminal, gate or platform, seat; booking code | Free, on by default |
| Product | Name · **price** (and change since saved) · store | Price, store, brand, availability, description, price history | Price drops (Pro) |
| Web link | `site › path`, title, snippet (like a search result) | Site, published | — |
| Other | Title · summary or picture description | — | — |

`ItemRecord.saveType` decides the type from what the item states about itself, in
this order: travel, show, receipt, product, article, web link, other.

## Where each field comes from

Exact sources first; the on-device model only fills what they leave empty, and
built-in rules last. Each field keeps its source, shown under it in Details.

| Source | Gives |
|---|---|
| The page's own data (schema.org JSON-LD, Open Graph and `product:price` tags) | Articles, products, events; `FlightReservation`, `TrainReservation`, `BusReservation`, `EventReservation` |
| A Wallet pass (`.pkpass`) | Boarding passes (flight, train, bus, boat) and event tickets |
| A calendar file (`.ics`) | Event or trip name, start, end, location |
| A boarding pass barcode (IATA BCBP, read from any photo or PDF) | Route, flight number, date, seat, booking code |
| Text rules (English, Chinese, Japanese) | Flight and train tickets and itineraries: an agent's IATA itinerary table (ORIGIN/DES, FLIGHT, DATE, TIME, TERMINAL; airports as "PVG - Shanghai" or codes alone, "HGH/SYX", their cities from `Airports`; each leg, its flight as printed, "JL086"; days without a year, "07Jun", in the issue date's year, or in full, "2021-05-01"; times with or without a colon; the issue and booking dates passed over); an itinerary listed leg by leg (Trip.com's: each leg's two times with their days, its airports by name, Pudong is Shanghai's PVG, its flight); an airline's own e-ticket or confirmation (`FlightStops`: Japan Airlines, Singapore, United, Emirates, Delta, British Airways, KLM, Air France and Air Canada's layouts; each airport, by code or name, matched with its time whether the text came out row by row or column by column, the stops put in the order they happen by each airport's time zone, so a page's summary only repeats them and a row whose arrival is printed higher still reads right; days as "20-Oct-2026", "06 Nov 26", "Mon, Nov 2"; 12-hour times; a row's two terminals); 12306 tickets, and the order's screen in the app (its stations written without "站" beside the train number, its links "经停站" and "变更到站" passed over, the times under the stations, each passenger's seat, the 检票口); Shinkansen and limited expresses (のぞみ23号, 発/着, 号車・番・席); European and American trains (ICE 597, München Hbf → Berlin Hbf); an itinerary's airports in columns, code over city; dates day first, 17.11.2026. Show, concert and game e-tickets (`ShowText`: start and doors, venue, seat, in English, Chinese and Japanese), for devices without Apple Intelligence. Receipts |
| On-device OCR of a PDF's pages | A PDF that is a picture of its pages (a scanned ticket, an itinerary saved as an image): its first three pages read as pictures (down to small print, a 250th of the page's height; by the document reader and the text reader, the surer kept), their lines put in rows as laid out (`PageRows`: top to bottom, each row from the left, a watermark last), full-width punctuation from Chinese or Japanese recognition read as plain, then by the rules above; its words kept for search. Development builds write what was read, and what it was read as, to the console ("⏱ picture text") |
| Document properties (PDF, Word) | Title, author, created |
| Apple Intelligence, when available | Type, summary, dates with their roles, places, travel route and number |

The model's dates and places are kept only when the text supports them
(`Grounding`). Dates found in text are listed apart, with the words around them
(so "Oct 21 – Oct 26" reads with its meaning). A date whose meaning isn't known
("mentioned") isn't listed.

## Lifecycle

1. **Save** from Share, Safari, + in Later, Services, Quick Capture. From apps
   whose share panel has no system Share (Taobao, JD, Shein…): **Copy Link**, then
   the "Copied a link?" banner's system Paste button in Later (iPhone and iPad; it never asks
   "Allow Paste?", so it can't be refused), or the **Save Clipboard
   to Laterwise** shortcut (Back Tap, the Action Button, Siri). Shortcuts also has
   **Save to Laterwise** for a link or text. A screenshot of the product works too
   (Screenshot Rescue reads its price). A file of no known kind shared with a link
  (Taobao's share sends one) isn't kept: only pictures, PDFs, passes and the like are.
2. **Recognize** the type and **extract** its fields (above).
3. **Remind** (shows and travel): defaults per kind in Settings, changeable on each
   item. Reminders ignore quiet hours and the daily limit: they were asked for.
   - Show: the evening before at 18:00, and 2 hours before.
   - Flight: 24 hours and 3 hours before.
   - Train, bus or boat: 1 hour before.
   - A trip of several legs is reminded of where it sets off: its first leg, and each
     leg leaving a day or more after the one before it landed (the way back, the next
     city); not a connection (`TripFields.beginsStretch`).
4. **Upcoming** lists shows and trips by date, soonest first.
5. **Finish**: the morning after a show or a trip's last leg, it moves to Done,
   with Undo. Receipts, articles and products stay until finished by hand.

## Products and price comparison

Shopping saves (Amazon, eBay, Shopify stores, Temu, Shein, Taobao, JD…) are for
comparing before buying.

- **Where the price comes from**, most exact first:
  1. The page's data (schema.org, `product:price` and `og:price` tags, microdata).
  2. The price the page shows, read by `laterwisePrice()`
     (`Extensions/Shared/ProductPrice.js`): a price box with the old price and the
     one paid now (Temu's `#goods_price`, its class names made anew each build: the
     amount in the largest type, not struck through, the other one kept as the full
     price; an amount Temu writes twice, a copy for screen readers, "$29.96$29.96",
     is one amount), the shop's own price element (Amazon,
     Target, Shein, eBay, Walmart, Best Buy, AliExpress, Taobao/Tmall, JD, Zara,
     Uniqlo; Costco's in parts, `Text_single-price-whole-value` with the sign and cents
     beside it, `Text_promo-original-price` kept as the full price), else the largest currency amount near the product's name, not struck
     through and not a discount or coupon ("Save $5", "领券减¥1"); an amount set in
     parts (a small ¥ and cents, large yuan) counts at the size of its largest
     part. Digits a shop draws as pictures read as "?" (JD's app pages, "¥2??89"):
     no price is read from them, and a promotion's price ("1元福利包…¥1.00") is never
     the product's. Then a picture of the page's top, taken in memory and read on the
     device (`PagePictureReader`), gives the price a person sees: the amount in the
     largest type, by the same rules (it asks "Correct?"). Nothing of it is kept.
     JD sets its price's digits in a font of its own (JDZH-Regular-Price), so on JD
     the page's text is never read for the price: a picture of its price element
     (`#main_price` on the phone, `.product-price-panel` on the Mac), enlarged, is.
     On the Mac the panel's large price (`.product-price--value`, after the national
     subsidy where it says "国补领后") is the price, as `#main_price` is on the phone;
     the full price set small and gray beside it is kept as the product's full price,
     shown struck through beside the price. Both are read from their text, as is a
     price the person taps, unless that text is in JD's price font (then a picture).
     Amazon's phone pages are titled "Amazon.com" alone, with no `og:title`: Safari's
     share (and the Laterwise button) sends the name the page shows (`#productTitle`,
     as `laterwise:name`; Taobao's, Tmall's, JD's and Pinduoduo's phone pages, titled
     "商品详情", by the elements `ShopPage.productName` reads, else the longest words
     set as a title near the page's top: their class names change with each build),
     which titles the item; a shop's bare name ("Amazon.com",
     "Walmart.com") is no product's name (`PageText.namesOnlyTheShop`), so the name a
     page read later shows takes its place.
     Amazon's pages name no picture in their tags either: Share and the Laterwise button
     send the one the page shows (`laterwise:image`, Amazon's main picture in its largest
     size from its `data-a-dynamic-image`, else the largest picture near the top), and the
     app's own page read finds it the same way (`ShopPage.productImage`).
     A plain request for a JD item lands on JD's home page: its slogan title
     ("京东(JD.COM)-正品低价…") and its own description are no item's, and give way to
     the product page's name and description, and its picture (`og:image`, Amazon's
     `#landingImage`, else the largest picture near the top) where it had none. An item that kept such a page's words
     (or words that don't name the product its page names) gets its page's words when
     Check Price, the pipeline or the shop page sheet reads the page
     (`replaceStandInPage`): the AI title and summary made from the old ones are
     dropped and the item is understood again. Its derived version stays, so another
     device's copy of the old ones doesn't win the sync. JD's Mac page names the
     product in `.sku-title-name`; a price or a payment plan ("￥10.80 x 3期") is never
     taken for a name, and one taken earlier gives way. Taobao and Tmall name it in
     a `.mainTitle--…` span whose `title` holds the whole name; a tab's label
     ("用户评价·600+") is no name. A Chinese shop's name loses its bracketed promotion
     before it and the selling words after it: "【国补叠加教育优惠/以旧换新】 Apple/苹果 Mac
     mini 台式主机 2024款 M4 芯片 设计办公 优惠直降 官方正品" is "Apple/苹果 Mac mini 台式主机
     2024款 M4 芯片" (`ProductName.cleaned`).
     JD shows its prices only to signed-in people, so a JD link with none asks for
     the sign-in. A PDF
     of the page wouldn't do: its text is the page's text, pictures and odd fonts
     included. It runs in Safari (the Laterwise button and Share) on the page as the
     person sees it, and in the app's own WebKit page for Check Price and for shop
     links shared from apps. The script is copied verbatim into `PageCapture.js`
     and `content.js`; a package test keeps the three the same. Safari on iPad may
     share a shop's page (Taobao's, JD's) as its words alone, with neither the script's
     results nor the link: the Safari extension's note of the page on screen
     (`RecentPage`) gives the link when the words are its title or description (or,
     within ten minutes of its showing, its whole title however short: "商品详情"), and
     the price is read in the app's WebKit page, as for a link shared from an app.
  3. The price in the text a shopping app shares, or in the link itself: Taobao and
     Tmall share links lead to an address with `price=` in it, the price when shared
     (`ProductPage.linkPrice`; used when saving, never by Check Price). The page's
     description tags as the WebKit page got them fill a missing description.
  4. **Open Shop Page in Laterwise…**: the page in a sheet, for when the shop wants
     to check the person is a person (Shein), or the price needs a size or a sign-in.
     The person deals with the page; Laterwise fills the sheet's Price field with the
     price the page shows, and the person can change it (their own coupon, or a price
     the page draws as a picture) before **Save**, which records it as theirs. Cancel
     records nothing. **Pick on Page** waits for a tap on the price: the element tapped
     grows to the smallest one holding a whole amount, is read (its text, or a picture
     of it where the text can't be trusted, as on JD) and fills the field. On Save, its
     element path is remembered for the shop's host (`PriceSpots`, on this device:
     a shop's phone and Mac pages differ), and every later read on that shop looks
     there first, back to the usual ways where a page has no such element.
  5. A screenshot: **Read Price from Screenshot…** reads its prices on the device
     and the person picks the real one.

  The first price seen is kept, so the card can say "↓ $50 since saved".
- **Deals**: a lower price the page labels as after a subsidy, a coupon or a trade-in
  ("到手价", "券后价", "国补后", "国家补贴价", "换新价"…) is kept beside the price
  (`ProductFields.deal`, found by `PriceText.deal` in the page's words) and shown under
  it: "¥26,124 · 国补后 ¥24,624". Laterwise reads only the shop's own page; it doesn't
  search the web for other prices.
- **Names**: an item a shopping app shared with only its link ("e.tb.cn",
  "mobile.yangkeduo.com") takes the name its page shows (its title tags, headline or
  goods-name element), never the shop's own name; a name the app's text or the person
  gave stays.
- **Japan's shops** (Amazon.co.jp, Rakuten, Yahoo! Shopping and LOHACO, Mercari,
  ZOZOTOWN, Yodobashi, Bic Camera, Uniqlo and Muji's Japanese stores, Qoo10…) are shops
  (`ProductPage.shopHosts`). "¥" and "￥" are yen on a Japanese shop's page and yuan on a
  Chinese shop's, whatever the words around them say (`ShopLink.currency`, applied when
  a page is read, when a price is recorded, and to a price check's news; a price kept
  before in the other is relabelled, its history kept). A price read from the page a
  link ended up at is in that shop's currency (`RenderedPage.finalURL`), and "￥" by
  Amazon's short link in Asia (`amzn.asia`, what its Japanese app shares) is yen. Without a shop's link (a
  screenshot of a shopping app), "￥" in Japanese words (kana, or 価 and 込, which Chinese
  doesn't write) is yen, unless they say 元 or 人民币. Yen shows as Apple formats it for
  the person's language ("¥1,980", "JP¥1,980" in Chinese); "元" is only ever yuan
  (Japanese writes yuan as "元"). Their price elements are read by name
  (Mercari's `data-testid="price"`, Yodobashi's `#js_scl_unitPrice`, Yahoo!'s
  `.elPriceNumber`, Rakuten's `.price2`…), a price before tax ("税抜", "税別") counts for
  less than the one with it, and coupons, points back and installments ("クーポン",
  "還元", "月々") aren't the price. Their titles lose the shop's words ("【楽天市場】…：shop",
  "… by メルカリ", "ヨドバシ.com - …【無料配達】", "… - 通販 - Yahoo!ショッピング").
- **Variants**: another size or colour of a product is a product of its own. Saved
  from its page, it's a new item, not the one saved renamed: the link shared decides
  (Amazon's page gives its main variant, the 256GB iPhone, as every variant's
  canonical link; the page's own ASIN is the one chosen), and where a shop's link stays
  the same, a name that names another storage size, screen size or colour ("512GB",
  "15-inch", "ホワイト") does. Variants' own link parameters (Rakuten's `variantId`,
  Uniqlo's colour and size codes, ZOZOTOWN's `did`) tell links apart. Two sizes are
  never one comparison group: "256GB" and "512GB" aren't the same product at two prices.
- **Amazon's picture**: its products' pictures are under `/images/I/`; its own (Prime's
  badge, a deal's) under `/images/G/` are never a product's (`PageText.isLogoImage`), and
  its main picture is looked for by name (`#landingImage` first), not by whichever
  matching element the page has first.
- **Which price**: the one everyone pays now, after the shop's own sale price, but
  before what depends on the person (a coupon to claim, a subsidy, a member or
  new-customer price): prices are compared across shops, so they must be alike. An
  amount labelled that way ("补贴后", "券后", "会员价") counts for less than a plain
  price on the same page and is taken only when it's the only one; the person's own
  price goes in the shop page sheet or Edit Details.
- **Check Price** on a product (its screen, or its row in a group's Compare list)
  reads the page again and records the price. Up to 60 checks are kept as its price
  history. First a plain request (the page's tags, schema.org data, or the price Target,
  Shein and Walmart keep in their page scripts); else the WebKit page, one at a time,
  in an invisible window so the shop's scripts run as for a person. A shop link saved
  with too few words for a summary (a shopping app's share) also takes the words the
  WebKit page shows.
- **Check Prices** on a group's title line checks all its products at once (Pro; free
  users check them one by one, or get the paywall from that button).
- **Target price** (free): "tell me when it's at or under ¥299". Any check that
  crosses it (Check Price, a Safari refresh, Pro's Price Watch) sends a notification,
  once per crossing; lists mark the product "Under target".
- **Safari refresh**: saving a product page that's already saved (Safari's Laterwise
  button, or Share) updates that product instead of saving it twice: the page as the
  person sees it, prices behind scripts or a sign-in included, is read again.
  `ProductURL.key` decides it's the same product (Amazon by its ASIN; shops by their
  product parameters, without tracking ones). A highlight or a note is a new save.
- **Price Watch** (Pro): Off, Daily or Weekly, on a product (its Price section) or a
  group (its menu), for its products without their own (`PriceWatch.effective`: the
  product's own; else its groups' most frequent; else Daily for a product with a
  target price; else Off). Watched products due are read a few at a time while
  Laterwise runs, when it comes to the front and every three hours while it's open
  (iOS gives no reliable way to load shop pages in the background), and a drop is
  announced. One Laterwise can't read itself (the shop showed its sign-in, or only
  its app opens the link) gets a reminder instead, when it's due, in the day
  (`priceCheckReminders`), opening the item. Checks stay on the device, at the pace
  set, and never get past a shop's sign-in or robot check for the person.
  With Pro, lists mark a watched product **Watching** (`watchedProductIDs`), and the
  product's Auto Price Watch row says when it's next checked (or, for one only its
  app opens, next reminded). A product in a group that watches prices shows the
  group's setting, named, instead of a picker: it's set once, in the group's menu,
  not again on each product. One that already had its own setting keeps it, with
  Default to follow the group. The group's header shows "Watching prices daily".
- **The item's screen**: Price (the price, the target, **Auto Price Watch**, the
  history), then **Manual Price Check**: Check Price, Open Shop Page… and Read Price
  from Screenshot…, one width. Without Pro, Auto Price Watch is an "Unlock with Pro"
  button; the paywall lists Pro's features with the one asked about first, marked,
  and opens from the window's root (from a list's section it was presented again on
  every redraw, and flickered as it closed).
- **Chinese marketplaces** (JD, Taobao and Tmall, Pinduoduo: `ShopLink.isChineseMarketplace`):
  their pages' words around the product are the shop's (the person's nickname,
  "已买到的宝贝", "同款最低价"), so no summary or description is shown for their
  products; the seller is, as the shop (JD's `.top-name` or `.shopNameInfo .name`,
  Taobao's and Tmall's `.shopName--…` title, a Tmall brand store's logo by its name),
  in place of the marketplace's own name (`fillStore`).
- **Pro**: a notification says
  when a price drops, and the same product saved from several shops is put in a
  **comparison group** on its own. Comparing is Pro: on Free, saving the same
  product from another shop makes a suggested group and opens the paywall once it's
  found (`PipelineRunner.takeFoundComparisons`), and a group of products offers
  "Compare Prices with Pro" in place of its Compare list. A group's products are
  listed once, in Compare, cheapest first; its other saves under Items.
- **Shop sign-ins** (`ShopSession`): a shop's "session" cookies, which many keep a
  sign-in in (Pinduoduo) and which the system drops when Laterwise quits, are kept in
  the Keychain on this device and put back before a shop's page opens. A shop can
  still end a sign-in itself (Pinduoduo, when its own app signs in).
- **A pasted Taobao, JD or Pinduoduo link** opens its shop's page in Laterwise as soon
  as the item is saved, no wait in front of it: the person signs in on the page if the
  shop asks, and Save keeps the price it shows (read, or picked); Cancel leaves the item
  saved without one.
- **The shop's page in Laterwise** behaves as a browser: a sign-in window a page opens
  (Google, Apple, Facebook) opens over it and closes when done; a link to a new tab
  opens in place; a link to the shop's own app ("bestbuy://") isn't followed, nor taken
  for the shop turning the page away; a banner's "Continue in browser" is tapped once
  (by the price reader too); and after a sign-in that lands elsewhere (JD's home page),
  the page that asked for it opens again. A shop that keeps dropping the connection
  (Best Buy may) is tried twice more, then gets a page saying so, with Open in Safari and
  Try Again.
- **Asked to sign in on the product's page**: a Chinese marketplace's page with a
  prompt to sign in in sight ("立即登录", "登录查看价格") or its price's digits masked
  (JD's "¥9??9") gives no price, not even the shop link's: the item asks for the
  sign-in, and a picture of the masked price is never read ("9229").
- **No price found**: a product read without a price (not for want of a sign-in) is
  marked "No Price" in Later, and its Price section says why with one button: Open Shop
  Page.
- **Prices by place**: shops that price by store or ZIP code (Walmart, Costco, Target,
  Best Buy, JD…: `ShopLink.pricesByPlace`) say to set it once on the shop's page in
  Laterwise, whose cookies every check uses. Laterwise doesn't ask for the device's
  location, nor keep a ZIP code of its own: each shop keeps its own way.
- **Same product?** (`ProductMatching.matches`): the same product link; else model
  numbers decide ("WH-1000XM5" isn't "WH-1000XM4"; sizes like "16GB" aren't model
  numbers); else two brands that differ, or prices more than 3× apart, are different
  products; else the names need two telling words in common (three character pairs
  in Chinese or Japanese), shop and marketing words not counted.
- A shop is known by its host (`ProductPage.isShop`), less the hosts in its domain that
  aren't its shop: a place shared from Apple Maps (maps.apple.com) is a place, not
  something to buy.
- Some items only a shop's app shows: Pinduoduo's 多多买菜 shares lead to a page urging
  its mini program (`ShopLink.opensOnlyInApp`). They aren't read from the web; the row
  says **In App Only** and the Price section points to a screenshot.
- A shop link whose page was the shop's sign-in is marked (`TypedFields.needsSignIn`):
  its row says **Sign In** and its Price section offers **Sign In on the Shop's
  Page…**, until a price is recorded.
- Some shops show a product only to signed-in people: Pinduoduo (yangkeduo.com) sends
  every page to its sign-in, and Taobao's page shows nothing without one. A page whose
  title names only the shop ("拼多多", "商品详情页") gives no title or description
  (they'd be the shop's), and its link still gets the Price section. Laterwise
  can't use the shop apps' sign-ins (each app's are its own, and iOS keeps them
  apart), so the person signs in once in **Open Shop Page in Laterwise…**; the page
  remembers it, and Check Price reads as them from then on.
- Some prices are shown only after a check, to signed-in people (member prices) or
  only in a shop's app; then Check Price says it couldn't read a newer one, and the
  shop page sheet, a Safari refresh or a screenshot is the way to update it. The
  WebKit pages share the app's own web data (not Safari's), kept on the device, so a
  check passed once in the sheet isn't asked again by Check Price. Laterwise never
  signs in to a store for the person or sends anything but the page request. No
  server or scraping service is involved.

## Correct?

Fields read by rules or a model, rather than stated by the item, are put to the
person once on the item's screen (`ItemRecord.needsConfirmation`): a trip or show
read from text or by Apple Intelligence, any receipt, and a product price picked
out of a page's layout or a shared text.

- **Correct** marks them as the person's (`FieldOrigin.user`).
- **Edit…** (also **Edit Details…** in the item's menu, for trips, shows, receipts
  and products) opens a form; what's saved is the person's. A corrected price
  replaces the misread one rather than counting as a price change.
- **Not a Trip / Show / Receipt / Product** drops those fields and records the type
  in `TypedFields.rejected`, so reading the item again never makes the same guess.

Reading an item again (a re-save, a newer extractor) keeps the person's sections and
rejections; a product's newer page price is still recorded.

## Papers and stories

A page's tags for search engines name a paper or a story (`ArticleTags`): Google
Scholar's `citation_*` (arXiv, ResearchGate, journals, bioRxiv, ACM, IEEE, Nature),
Dublin Core's `dc.*`, PRISM's, and Open Graph's `article:*` and `author` (news sites,
blogs, WeChat). A paper has a title with its authors, journal or DOI; it gets its
authors (Scholar's "Lee, Ann" as "Ann Lee"), where it appeared ("arXiv" for an arXiv
ID), its date, DOI and abstract. A story gets its author and date. A paper's PDF on
arXiv, OpenReview, bioRxiv or medRxiv, or the ACL Anthology is read from its own page
(`PaperLink`); the link saved stays the PDF's. Another PDF on the web, whatever type
it's served as ("binary/octet-stream" is common), is read whole: an e-ticket or
itinerary is a trip, named by where it goes, else it gives its own title and author. The
Safari extension sends only a PDF tab's link and title (with its button, and in
`RecentDocument` for the share sheet); Laterwise fetches the PDF itself, and a link
saved with its PDF file (as Safari shares it) is read from the file. A PDF's link that
turns Laterwise away (401, 403) or answers with a page instead (a sign-in, a code to
enter) marks the item (`TypedFields.pdfNeedsSignIn`: "Sign In" on its row, and Sign In
to Get the PDF on its screen). That opens the link in the built-in browser, with the
app's own web data (as shop pages), where the person signs in or enters the code; the
PDF the site then sends is downloaded there, kept as the item's file (`attachPDF`) and
the item read again from it. A paper's own page sent instead keeps what it says of
the paper; a sign-in page's words are not kept. The iPhone share extension takes the PDF Safari shares (a predicate
activation rule, not the Mac's keys). Safari on iPad may share a PDF it shows as the
document alone, with no link, or as nothing at all. Any web link in what it sends is
used; else an arXiv file name ("2602.11106v1.pdf") gives its PDF's link; else the
Safari extension's note of the PDF tab just open (`RecentDocument`: PDFs only, the
latest, 20 minutes, again each time it's shared) gives it, for nothing shared, for the same file, or for Safari's Start Page drawn as a PDF ("Start Page.pdf", which is dropped);
else the file is kept, and an arXiv paper is known by the
identifier printed down its first page ("arXiv:2602.11106v1"), which gives it its own
page's authors, abstract and venue. A paper's title and abstract keep their math as
TeX ("$\mathcal{O}(n^2)$"), which its page draws: it's shown in Unicode's symbols
(`MathText`: "𝒪(n²)", Greek letters, operators, ℝ, scripts, a/b), and a lone "$5" stays
a price.

## Saved again

A link or a file saved again with nothing new (no highlight, no note) is the one
already there (`Ingestor.bringBack`): it comes back to Later, with the new intent or
reminder, no second copy is made, and the window says "Already in Laterwise". Links
match by `SavedLinks.key` (no "www.", trailing "/" or tracking parameters); files by
name and size. The app keeps the saved links' keys in the App Group, so the share
sheet says so before saving. A product saved again reads its price again, as before.

## Reading reminders

Saving to read, the Save sheet (and New Note or Link) offers "Remind Me to Read":
this evening, tomorrow, the weekend, next week or a time of one's own. It's an action
on the item, "Read it", with `remindAt`: it rings then, through quiet hours, and
shows in the item's Actions; one without asks there. Free keeps one at a time
(`ReadReminder.freeLimit`): another opens the paywall in the app; the share sheet,
which can't show it, says so (the app keeps the allowance in the App Group).

## Book pages (iPhone and iPad)

+ › Scan Book Pages… opens the system's document scanner (`DocumentScanner`), which
finds each page, straightens it and takes as many as are scanned. The Save sheet asks
for the book (the last one, and the others scanned, a tap away) and why. One scan is
one item, however many pages it has (with Pro; Free saves one page per scan, the one
the person taps, and scanning again saves the next): a passage or a chapter kept to read or refer to,
not ten rows in Later. Its pages are saved together as a PDF (`BookPageSheet.pdf`): each
page's picture, at most 2,400 pixels on its longest side, with the text read from it on
the device set unseen beneath it, so the PDF can be searched and its text selected, as
a scanner's PDF can. It's titled by the book and the pages' printed numbers ("Book · pp.
192–195", `BookPage.pageNumber` reading each page's foot or head, running heads with a
chapter's number too) and kept in the book's own group (📖, `GroupRepository.bookGroup`),
with the book's other scans. Pages are kept in Laterwise only, not in Photos. "Text on
the Pages" shows what was read; "Save a Passage…" keeps part of it as a quote of its
own, with where it's from, in the same book's group.

A book page's words are read by Live Text (`LiveText`, VisionKit's `ImageAnalyzer`),
the reading Photos uses to select and copy text, from the page at full size; Vision's
reading gives where each line sits, and is the words' fallback. Live Text reads a
paragraph as one line, so its lines go where Vision's are only when the two readings
match line for line; otherwise they run down the page in reading order. Each is set
small enough to stay on the page on one line: text off the page isn't in the PDF's
page text, and a long paragraph would lose most of its words. Other pictures' text
is read in its own language (`VisionImageAnalyzer.recognizedText`): read once in
the person's languages, and again with the language most of it is in first when that's
another (`TextLanguage.dominant`: Chinese, Japanese, Korean by their scripts; German,
French, Spanish and other Latin-script languages by their words). Vision reads a
language best first among those it's given: a Chinese page read with English first
comes out wrong ("简老行对话" for "同步性对话").

The book can be named by its barcode: Scan the Barcode (the camera reading EAN-13
live, `ISBNScanner`), or a back cover among the pages scanned, gives its ISBN
(`ISBN.normalized`, checked by its check digit), which is looked up on Open Library,
then Google Books, then Apple Books (`BookLookup`); a Chinese book's (978-7…) is looked
up on Douban first, which knows nearly every book published in China and is reachable
there, where Google Books isn't. Each is given six seconds. Only the ISBN is sent, and
only then. The title found fills the Book field, with its author and publisher shown
under it.

## Price tags (iPhone and iPad)

+ › Scan Price Tag… takes one photo of a shelf's price tag (`PriceTagCamera`). It's read
on the device (`ShelfTag.read`), in English, Chinese, Japanese, German, French and
Spanish: the price is the amount in the largest type that isn't a unit price ("$1.17
per kg", "Grundpreis 1 l = 1,19 €", "Prix au kg", "Precio por litro", "100mlあたり",
"单价"), the price it was ("Was", "statt", "au lieu de", "antes", "原价"), a saving, a
member's, multi-buy ("2 für 3 €", "2 por 12 €") or deposit price; one labelled as the
price counts for more ("零售价", "PVP", "Preis", "Prix"); in Japan the price with tax
("税込") is the one paid. Cents set small beside the whole amount ("1" and "19") are its
cents; a weight ("500 g") is never a price. The currency is the price's sign's, else a
sign elsewhere on the tag, else the region's. The name is a labelled one ("品名：…",
"Bezeichnung: …"), else the first line of the tag's larger type, not a banner ("SALE",
"OFERTA", "特价") or a field (its origin, size or code). The barcode is the one the
camera reads, or the 12 or 13 digits printed under it, with its check digit right (an
ISBN isn't a product). All of it is shown to check before saving.

The shop is picked from Apple Maps' shops within 200 m, else any place it knows there,
else a search for a supermarket (`ShopLocator`: location while in use, asked for only
here and not kept; one fix, waited for only once it's allowed), or from the shops tags
were scanned in before (`shelfShops`), or typed. Where location is off, the sheet says
so, with Settings a tap away.

Saved, it's a product item of its own (an image whose `typedFields.product` is the
person's: `origin: .user`, with `barcode`), the photo kept in Laterwise only, at most
1,600 pixels on its longest side. The same product scanned again in the same shop
(`shelfProduct`: the same barcode, or without one a name at least 80% alike) isn't a
second item: Update adds today's price to its history. The same barcode in another
shop is the same product (`ProductMatching`), so the two join a comparison group, as
links do (comparing is Pro; saving is free). A tag has no page to check: its price
changes only when its tag is scanned again.

## Highlights

A highlight opens at its place: its link carries a text fragment (`TextFragment`,
`#:~:text=`), which Safari scrolls to and marks. Browsers find such text only where it
starts and ends at a word; Chinese and Japanese have no spaces, so their quotes are
widened to the punctuation around them (from the words saved before and after), and
a long one is found by its first and last clauses. A browser looks for each part of a
fragment within one paragraph, heading or list item, so a highlight over several takes
its start from the first (after a heading of a word or two, which the page's contents
would match first) and its end from the last. The link is built again from the
quote each time it's opened, so highlights saved earlier benefit too. Highlights are
never limited: saving is free.

## Sharing

Sharing an item sends the thing itself, whole: its link (which messaging apps preview)
or its file. Where a message has room for words (Messages, Mail, a chat app), one line
follows it: "Saved with Laterwise", with the App Store link (`SharedFrom`); not with a
link copied, AirDropped, added to the Reading List or saved to Files. Settings ›
Sharing turns it off. "Share as Card…" draws the item as a picture (`ShareCard`: its
picture, title, price or words, where it's from, and a small Laterwise mark) for where
links don't preview well (WeChat Moments, a story), shared with its link. Nothing is
uploaded: no one needs Laterwise to see what was shared.
