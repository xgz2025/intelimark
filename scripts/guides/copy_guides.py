#
#  Copyright © 2026 Gaoliang Luo. All rights reserved.
#
#  This software and associated documentation are proprietary
#  and confidential. Unauthorized copying, modification,
#  distribution, or use of this software is strictly prohibited.
#
#  Created by Gaoliang Luo.
#
# What the YouTube guides show and say: each guide's cards, its steps (the recording's cuts
# under SCREENSHOTS_DIR, what to do, why), the subtitles' Japanese and Chinese, and the
# YouTube title, description and tags. Pro features are labelled as Pro, on screen and
# in the description.
#
# A cut: src, start, end (seconds in the recording), speed (2 plays it twice as fast), and
# optionally crop (x, y, w, h in the source's pixels) and blur: boxes over people's names
# and faces in a share sheet, as (from, to, x, y, w, h), times in the source and the box
# in fractions of its size. A step without cuts shows `still` (source[, frame time]).

HL = "iPhone/highlight.mov"
ART = "iPhone/Add_Article.mov"
SHOP = "iPhone/online_shopping_price_comparing.mov"
MAC_SHOP = "Mac/add_online_shopping_products_and_compare_price.mov"
TRACK = "iPhone/price_track_beauty_product.mov"
TRACK_ON = "iPhone/iphone_price_tracker_en.MP4"
TRACK_SHOT = "iPhone/iphone_price_tricker_en.PNG"
BOOK = "iPhone/iphone_book_scan_en.mp4"

# The share sheet's row of suggested people, while it's up (lower and higher sheets).
LOW_ROW = (0.47, 0.535, 0.53, 0.155)
HIGH_ROW = (0.47, 0.175, 0.53, 0.175)


def cut(src, start, end, speed=1.0, **extra):
    return dict(src=src, start=start, end=end, speed=speed, **extra)


def blur(t0, t1, box):
    return (t0, t1, *box)


FOOTER = """Laterwise saves pages, PDFs, products and tickets with the reason you saved them, and brings them back when they matter. No account and no server: your saves stay on your devices and in your own iCloud.

Download Laterwise on the App Store: https://apps.apple.com/app/id6822739724
For iPhone, iPad and Mac (iOS 26 and macOS 26 or later).
More about Laterwise: https://www.veloworkspaces.com/laterwise/

{pro}
Free always includes unlimited saving, search, iCloud sync and the Weekly Review. Laterwise Pro is $3.99 a month, $29.99 a year (with a 14-day free trial) or $79.99 once for lifetime."""

GUIDES = {
    "highlight": dict(
        short="Highlights",
        title="How to highlight web pages",
        subtitle="Mark what matters on any page in Safari, and find it again exactly where it was.",
        tags_on_card=["iPhone · iPad · Mac", "Pro: colors on the page"],
        intro_still=("iPhone/Highlight.PNG",),
        outro_still=(HL, 43.8),
        thumb_still=(HL, 8.7),
        thumb_lines=["Highlight", "any web page"],
        thumb_pro=False,
        recap=["Select text in Safari and tap a color (Pro), or use Share › Laterwise",
               "A page keeps all its highlights together in one item",
               "Open Page brings every highlight back, right where it was"],
        closing_note="Free keeps 3 highlights per page. Pro: any number, in five colors, shown on the page.",
        steps=[
            dict(title="Open an article in Safari", chapter="Highlight in Safari",
                 detail="Any web page works: news, blogs, docs, research.",
                 ja=("Safariで記事を開く", "ニュース、ブログ、資料、論文など、どのページでも使えます。"),
                 zh=("在 Safari 中打开文章", "新闻、博客、文档、论文，任何网页都可以。"),
                 cuts=[cut(HL, 1.3, 3.6, 0.9)]),
            dict(title="Select the words you want to keep", chapter="Highlight in Safari",
                 detail="A bar of five colors appears under your selection.",
                 ja=("残したい文を選択", "選択した文の下に5色のバーが表示されます。"),
                 zh=("选中想保留的文字", "选区下方会出现五种颜色的工具条。"),
                 cuts=[cut(HL, 3.6, 6.6, 0.85)]),
            dict(title="Tap a color", chapter="Highlight in Safari", pro=True,
                 detail="The highlight is drawn on the page and saved to Laterwise at once.",
                 ja=("色をタップ", "ページ上にハイライトが付き、すぐにあとで使うに保存されます。（Pro）"),
                 zh=("点一种颜色", "高亮立即标在网页上，并保存到留一手。（Pro）"),
                 cuts=[cut(HL, 6.6, 9.8, 0.9)]),
            dict(title="Add as many as you like", chapter="Highlight in Safari",
                 detail="Each new highlight joins the same page in Laterwise.",
                 ja=("いくつでも追加", "新しいハイライトは、あとで使うの同じページにまとまります。"),
                 zh=("想标多少就标多少", "新的高亮都会归到留一手里的同一个网页下。"),
                 cuts=[cut(HL, 12.4, 16.8, 1.4), cut(HL, 20.6, 27.6, 1.7)]),
            dict(title="Find them all in Laterwise", chapter="Your highlights",
                 detail="The page sits in Later with its highlight count. Open it to see every "
                        "highlight, and Copy All Highlights (Pro) to paste them anywhere.",
                 ja=("あとで使うで一覧に", "ページは「あとで」にハイライト数付きで並びます。開くと全ハイライトが見られ、"
                                      "「すべてのハイライトをコピー」（Pro）でどこにでも貼り付けられます。"),
                 zh=("在留一手里集中查看", "网页出现在“稍后”列表里，并显示高亮数量。打开即可看到全部高亮，"
                                    "“拷贝全部高亮”（Pro）可粘贴到任何地方。"),
                 cuts=[cut(HL, 32.0, 36.3, 0.9)]),
            dict(title="Tap Open Page", chapter="Open it later",
                 detail="Safari opens the page with every highlight marked, right where you left it.",
                 ja=("「ページを開く」をタップ", "Safariでページが開き、すべてのハイライトが元の場所に表示されます。"),
                 zh=("点“打开网页”", "Safari 打开网页，所有高亮都在原来的位置。"),
                 cuts=[cut(HL, 36.3, 44.3, 1.25)]),
            dict(tip=True, title="No Pro? You can still highlight", chapter="Open it later",
                 detail="Select text, tap Share, then Laterwise. Free keeps 3 highlights per page; "
                        "Pro keeps any number, in five colors, drawn right on the page.",
                 ja=("Proでなくてもハイライトできます", "文字を選んで「共有」→「あとで使う」。無料版は1ページ3件まで。"
                                              "Proなら無制限、5色で、ページ上に表示されます。"),
                 zh=("没有 Pro 也能高亮", "选中文字，点“共享”，再选留一手。免费版每页保留 3 条高亮；"
                                   "Pro 不限数量，五种颜色，直接显示在网页上。"),
                 still=("iPhone/Highlight.PNG",)),
        ],
        youtube_title="How to highlight web pages on iPhone | Laterwise guide",
        youtube_intro="Highlight the words that matter on any web page in Safari, keep all of a page's highlights "
                      "together, and open the page later with every highlight back in its place.",
        pro_line="Highlights in five colors, marked on the page, any number per page, and Copy All Highlights are "
                 "part of Laterwise Pro. Free keeps 3 highlights per page.",
        tags=["Laterwise", "highlight web pages", "web highlighter", "Safari highlighter", "iPhone highlight",
              "read later app", "highlight articles", "save highlights", "Safari extension", "iOS 26"],
        hashtags=["Laterwise", "iPhone", "Safari", "productivity"],
    ),
    "articles": dict(
        short="Save articles",
        title="How to save articles and PDFs to read later",
        subtitle="Share from Safari, say why you saved it, and get reminded when it's time to read.",
        tags_on_card=["iPhone · iPad · Mac", "Free"],
        intro_still=("iPhone/Article.PNG",),
        outro_still=(ART, 21.5),
        thumb_still=("iPhone/Article.PNG",),
        thumb_lines=["Save it now.", "Read it later."],
        thumb_pro=False,
        recap=["Share any article or PDF to Laterwise",
               "Tap Read and pick when you want to read it",
               "Title, authors and abstract are filled in for you"],
        closing_note="Saving, search and sync are free. Free has 1 read reminder at a time; Pro, any number.",
        steps=[
            dict(title="Open an article or a PDF", chapter="Save from Safari",
                 detail="In Safari, or any app with a Share button.",
                 ja=("記事やPDFを開く", "Safariでも、共有ボタンのあるアプリでも。"),
                 zh=("打开文章或 PDF", "在 Safari 或任何带“共享”按钮的 App 中。"),
                 cuts=[cut(ART, 0.3, 3.8, 1.0)]),
            dict(title="Tap Share, then Laterwise", chapter="Save from Safari",
                 detail="Laterwise is in the share sheet's row of apps.",
                 ja=("「共有」→「あとで使う」", "共有シートのアプリの列にあります。"),
                 zh=("点“共享”，再选留一手", "留一手在共享面板的 App 一栏里。"),
                 cuts=[cut(ART, 3.8, 8.1, 1.0, blur=[blur(6.5, 6.75, (0.47, 0.45, 0.53, 0.3)),
                                               blur(6.7, 8.1, LOW_ROW)])]),
            dict(title="Say why you're saving it", chapter="Save from Safari",
                 detail="Tap Read. Buy, Try, Go, Decide and Reference are there for other saves.",
                 ja=("保存する理由を選ぶ", "「読む」をタップ。ほかに「買う」「試す」「行く」「決める」「参考」も。"),
                 zh=("选择保存的理由", "点“阅读”。另有“购买”“尝试”“前往”“决定”“参考”等。"),
                 cuts=[cut(ART, 8.1, 10.6, 0.8)]),
            dict(title="Pick when to read it", chapter="Save from Safari",
                 detail="This Evening, Tomorrow, This Weekend… Laterwise reminds you then.",
                 ja=("読む時間を選ぶ", "今夜、明日の朝、今週末…その時間にお知らせします。"),
                 zh=("选择阅读时间", "今晚、明天早上、这个周末……到时留一手会提醒你。"),
                 cuts=[cut(ART, 10.6, 14.0, 0.85)]),
            dict(title="Tap Save. It's waiting in Later", chapter="In Laterwise",
                 detail="Title, authors and abstract come from the article itself, even from a PDF.",
                 ja=("「保存」。「あとで」に入ります", "タイトル、著者、要旨は記事から自動で読み取られます。PDFでも。"),
                 zh=("点“保存”，它就在“稍后”里", "标题、作者和摘要直接取自文章本身，PDF 也一样。"),
                 cuts=[cut(ART, 18.7, 23.0, 1.0)]),
            dict(title="Your reminder is set", chapter="In Laterwise",
                 detail="It's on the item's Actions, and a notification arrives at the time you picked.",
                 ja=("リマインダーも設定済み", "項目の「アクション」に入り、選んだ時間に通知が届きます。"),
                 zh=("提醒已设置好", "它在条目的“行动”里，到你选的时间会收到通知。"),
                 cuts=[cut(ART, 23.0, 26.0, 0.9)]),
            dict(tip=True, title="Copied a link instead?", chapter="In Laterwise",
                 detail="Open Laterwise and tap Paste & Save. Everything you save syncs to your iPad and Mac "
                        "through your own iCloud.",
                 ja=("リンクをコピーした時は", "あとで使うを開いて「ペーストして保存」。保存したものは自分のiCloudで"
                                          "iPadやMacにも同期されます。"),
                 zh=("复制了链接？", "打开留一手，点“粘贴并保存”。保存的内容会通过你自己的 iCloud 同步到 iPad 和 Mac。"),
                 still=(ART, 19.0)),
        ],
        youtube_title="How to save articles and PDFs to read later on iPhone | Laterwise guide",
        youtube_intro="Save any article or PDF from Safari in a few taps, tell Laterwise why you saved it, and get "
                      "a reminder when it's time to read. Title, authors and abstract are filled in for you.",
        pro_line="Saving, search and sync are free. Free has one read reminder at a time; Laterwise Pro sets any number.",
        tags=["Laterwise", "read later", "read it later app", "save articles", "save PDF iPhone", "Pocket alternative",
              "Instapaper alternative", "reading list", "research papers", "iOS 26"],
        hashtags=["Laterwise", "iPhone", "readlater", "productivity"],
    ),
    "compare": dict(
        short="Price comparison",
        title="How to compare prices across shops",
        subtitle="Save the same product from different stores and see the cheapest first.",
        tags_on_card=["iPhone · iPad · Mac", "Pro"],
        intro_still=("iPhone/Price_Compare.PNG",),
        outro_still=(SHOP, 49.0),
        thumb_still=(SHOP, 48.5),
        thumb_lines=["Same product.", "Cheapest first."],
        thumb_pro=True,
        recap=["Share a product from any shop, tap Buy, then Save",
               "Save the same product from other shops",
               "Laterwise groups them and lists the cheapest first (Pro)"],
        closing_note="Price comparison and Auto Price Watch are part of Laterwise Pro.",
        steps=[
            dict(title="Open a product in any shop", chapter="Save from each shop",
                 detail="Apple, Amazon, Target, Best Buy, Walmart… any store's page.",
                 ja=("どの店でも商品ページを開く", "Apple、Amazon、楽天など、どのショップのページでも。"),
                 zh=("在任意网店打开商品", "Apple、京东、淘宝、拼多多……任何店铺的页面都行。"),
                 cuts=[cut(SHOP, 1.8, 3.3, 0.75)]),
            dict(title="Share it to Laterwise", chapter="Save from each shop",
                 detail="From Safari's menu, or the Share button in a shop's app.",
                 ja=("あとで使うに共有", "Safariのメニュー、またはショップアプリの共有ボタンから。"),
                 zh=("分享到留一手", "从 Safari 菜单，或购物 App 的“分享”按钮。"),
                 cuts=[cut(SHOP, 3.3, 6.1, 0.9, blur=[blur(4.9, 6.1, LOW_ROW)])]),
            dict(title="Tap Buy, then Save", chapter="Save from each shop",
                 detail="Laterwise keeps the product with its price, picture and shop.",
                 ja=("「買う」→「保存」", "商品は価格、画像、ショップと一緒に保存されます。"),
                 zh=("点“购买”，再点“保存”", "商品连同价格、图片和店铺一起保存。"),
                 cuts=[cut(SHOP, 6.1, 7.8, 0.9)]),
            dict(title="Save the same product from other shops", chapter="Save from each shop",
                 detail="Here: Amazon, then Target. Each one keeps its own price.",
                 ja=("同じ商品をほかの店からも保存", "ここではAmazon、次にTarget。それぞれの価格が残ります。"),
                 zh=("从其他店铺保存同一商品", "这里依次是 Amazon 和 Target，每家的价格都会记下。"),
                 cuts=[cut(SHOP, 14.6, 23.2, 1.8, blur=[blur(19.0, 20.2, LOW_ROW)]),
                       cut(SHOP, 26.8, 35.0, 1.8, blur=[blur(29.6, 33.0, HIGH_ROW)])]),
            dict(title="Laterwise groups them for you", chapter="Compare",
                 detail="It spots the same product in Later and makes a Compare group.",
                 ja=("自動でグループに", "「あとで」の中から同じ商品を見つけ、比較グループを作ります。"),
                 zh=("留一手自动归组", "它会在“稍后”里认出同一商品，并建一个比价分组。"),
                 cuts=[cut(SHOP, 39.0, 42.6, 0.9)]),
            dict(title="See the lowest price first", chapter="Compare", pro=True,
                 detail="Every shop, cheapest first. Tap Check Prices to read them all again.",
                 ja=("最安値が先頭に", "すべてのショップを安い順に。「価格を確認」で一斉に再取得します。（Pro）"),
                 zh=("最低价排在最前", "所有店铺按价格从低到高排列。点“查看价格”重新读取全部价格。（Pro）"),
                 cuts=[cut(SHOP, 46.0, 49.0, 0.75)]),
            dict(mac=True, title="On your Mac, too", chapter="Compare", pro=True,
                 detail="Your groups and prices sync through your own iCloud.",
                 ja=("Macでも", "グループと価格は自分のiCloudで同期されます。"),
                 zh=("Mac 上也一样", "分组和价格通过你自己的 iCloud 同步。"),
                 cuts=[cut(MAC_SHOP, 51.6, 55.4, 0.8, crop=(640, 66, 2816, 1000))]),
            dict(tip=True, title="Want to know when a price drops?", chapter="Compare",
                 detail="Turn on Auto Price Watch (Pro) and Laterwise tells you. See our Price Tracker guide.",
                 ja=("値下がりを知りたい時は", "「自動価格チェック」（Pro）をオンにすればお知らせします。価格トラッカーのガイドもご覧ください。"),
                 zh=("想知道什么时候降价？", "打开“自动价格追踪”（Pro），降价时留一手会通知你。详见价格追踪教程。"),
                 still=(TRACK_SHOT,)),
        ],
        youtube_title="How to compare prices across shops on iPhone | Laterwise guide",
        youtube_intro="Save the same product from Apple, Amazon, Target or any shop, and Laterwise puts them side "
                      "by side with the cheapest first.",
        pro_line="Price comparison is part of Laterwise Pro, together with Auto Price Watch and price-drop alerts.",
        tags=["Laterwise", "price comparison", "compare prices", "price comparison app", "shopping app iPhone",
              "wishlist app", "save products", "best price", "Amazon price", "iOS 26"],
        hashtags=["Laterwise", "iPhone", "shopping", "pricecomparison"],
    ),
    "tracker": dict(
        short="Price tracker",
        title="How to track prices and get price-drop alerts",
        subtitle="Save a product once. Laterwise checks its price and tells you when it drops.",
        tags_on_card=["iPhone · iPad · Mac", "Pro"],
        intro_still=(TRACK_SHOT,),
        outro_still=(TRACK_SHOT,),
        thumb_still=(TRACK_ON, 5.9),
        thumb_lines=["Track any price.", "Know when it drops."],
        thumb_pro=True,
        thumb_shift=-60,
        recap=["Save a product from any shop with Buy",
               "Turn on Auto Price Watch: daily or weekly (Pro)",
               "Get an alert when the price drops or hits your target"],
        closing_note="Auto Price Watch and price-drop alerts are part of Laterwise Pro.",
        steps=[
            dict(title="Save a product from any shop", chapter="Save the product",
                 detail="Open its page, tap Share, then Laterwise.",
                 ja=("どの店からでも商品を保存", "商品ページで「共有」→「あとで使う」。"),
                 zh=("从任意店铺保存商品", "打开商品页，点“分享”，再选留一手。"),
                 cuts=[cut(TRACK, 4.8, 8.0, 1.0, blur=[blur(6.0, 6.35, (0.6, 0.55, 0.4, 0.35)),
                                                 blur(6.3, 7.65, (0.62, 0.1, 0.38, 0.3))])]),
            dict(title="Tap Buy, then Save", chapter="Save the product",
                 detail="Its price is saved with it.",
                 ja=("「買う」→「保存」", "価格も一緒に保存されます。"),
                 zh=("点“购买”，再点“保存”", "价格会一起保存。"),
                 cuts=[cut(TRACK, 8.0, 9.8, 1.0)]),
            dict(title="Open it in Laterwise", chapter="Watch the price",
                 detail="Find it at the top of Later and tap it.",
                 ja=("あとで使うで開く", "「あとで」の一番上にあるのでタップ。"),
                 zh=("在留一手中打开", "它在“稍后”列表最上方，点一下。"),
                 cuts=[cut(TRACK, 13.0, 16.9, 1.0)]),
            dict(title="Turn on Auto Price Watch", chapter="Watch the price", pro=True,
                 detail="Choose Daily or Weekly. Set a Target Price to hear only when it's at or under it.",
                 ja=("「自動価格チェック」をオン", "「毎日」か「毎週」を選択。「目標価格」を設定すれば、その価格以下になった時だけお知らせ。（Pro）"),
                 zh=("打开“自动价格追踪”", "选择“每天”或“每周”。设定“目标价格”，只在价格达到或低于它时提醒。（Pro）"),
                 cuts=[cut(TRACK, 17.0, 23.6, 1.0)]),
            dict(title="See how the price moves", chapter="Price history", pro=True,
                 detail="Later shows how much it changed since you saved it; the item charts every price.",
                 ja=("価格の動きをチェック", "「あとで」に保存時からの変動額、項目には価格のグラフが表示されます。（Pro）"),
                 zh=("查看价格走势", "“稍后”列表显示自保存以来的涨跌，条目里有价格走势图。（Pro）"),
                 cuts=[cut(TRACK_ON, 0.0, 6.0, 0.8)]),
            dict(title="Get an alert when it drops", chapter="Price history", pro=True,
                 detail="Laterwise sends a notification when the price falls, or reaches your target.",
                 ja=("値下がりでお知らせ", "価格が下がった時や目標価格に届いた時に通知します。（Pro）"),
                 zh=("降价就提醒你", "价格下降或达到目标价时，留一手会发通知。（Pro）"),
                 still=(TRACK_SHOT,), min=5.0),
            dict(tip=True, title="Price looks wrong?", chapter="Price history",
                 detail="Tap Check Price to read it again, or Read Price from Screenshot when a shop hides it.",
                 ja=("価格が違う時は", "「価格を確認」で読み直すか、ショップが隠している時は「スクリーンショットから価格を読み取る」を使います。"),
                 zh=("价格不对？", "点“查看价格”重新读取；店铺隐藏价格时，可用“从截屏读取价格”。"),
                 still=(TRACK, 22.5)),
        ],
        youtube_title="How to track prices and get price-drop alerts on iPhone | Laterwise guide",
        youtube_intro="Save a product from any shop, turn on Auto Price Watch, and Laterwise checks the price for "
                      "you, charts it and tells you when it drops or reaches your target price.",
        pro_line="Auto Price Watch, price history and price-drop alerts are part of Laterwise Pro.",
        tags=["Laterwise", "price tracker", "price drop alert", "price alert app", "price history", "track prices iPhone",
              "deal alerts", "wishlist", "shopping app", "iOS 26"],
        hashtags=["Laterwise", "iPhone", "pricetracker", "deals"],
    ),
    "book_scan": dict(
        short="Book scanning",
        title="How to scan book pages into a searchable PDF",
        subtitle="Point your iPhone at the pages. Laterwise keeps them as one PDF you can search.",
        tags_on_card=["iPhone", "Pro: multi-page scans"],
        intro_still=(BOOK, 9.0),
        outro_still=(BOOK, 47.0),
        thumb_still=(BOOK, 8.0),
        thumb_lines=["Scan a book.", "Search every word."],
        thumb_pro=True,
        recap=["Tap + › Scan Book Pages and point at each page",
               "Scan the barcode to name the book",
               "Read the PDF, or search and copy its text"],
        closing_note="Free saves one page per scan. Pro saves all of a scan's pages together.",
        steps=[
            dict(title="Tap + and choose Scan Book Pages", chapter="Scan the pages", pro=True,
                 detail="It's at the top of Later.",
                 ja=("＋ →「本のページをスキャン」", "「あとで」の上部にあります。（Pro）"),
                 zh=("点 +，选“扫描书页”", "就在“稍后”列表顶部。（Pro）"),
                 cuts=[cut(BOOK, 0.3, 3.4, 0.8)]),
            dict(title="Point the camera at a page", chapter="Scan the pages",
                 detail="It finds the page and captures it by itself. Turn the page for the next one.",
                 ja=("カメラをページに向ける", "ページを見つけて自動で撮影します。ページをめくれば次へ。"),
                 zh=("把相机对准书页", "它会自动识别并拍下书页。翻页继续拍下一页。"),
                 cuts=[cut(BOOK, 4.0, 19.2, 2.2)]),
            dict(title="Check the pages", chapter="Name the book",
                 detail="All the pages are saved together as one item: a PDF you can search.",
                 ja=("ページを確認", "すべてのページが1つの項目、検索できるPDFとして保存されます。"),
                 zh=("检查书页", "所有书页会一起保存为一个条目：可搜索的 PDF。"),
                 cuts=[cut(BOOK, 19.4, 23.6, 1.0)]),
            dict(title="Scan the barcode to name the book", chapter="Name the book",
                 detail="Title, author and publisher are filled in. Only the ISBN is sent to look it up.",
                 ja=("バーコードで本を特定", "書名、著者、出版社が入ります。検索に送られるのはISBNだけです。"),
                 zh=("扫条形码识别书名", "自动填入书名、作者和出版社。查询时只发送 ISBN。"),
                 cuts=[cut(BOOK, 23.6, 29.6, 1.1)]),
            dict(title="Tap Save. The pages are in Later", chapter="Read and search",
                 detail="Named after the book, with the page numbers printed on them.",
                 ja=("「保存」で「あとで」に", "書名と、ページに印刷されたページ番号が名前になります。"),
                 zh=("点“保存”，书页就在“稍后”里", "以书名和书页上印的页码命名。"),
                 cuts=[cut(BOOK, 29.6, 33.6, 1.0)]),
            dict(title="Read the PDF any time", chapter="Read and search",
                 detail="Tap View PDF and swipe through the pages.",
                 ja=("PDFをいつでも読める", "「PDFを表示」をタップしてページをめくります。"),
                 zh=("随时阅读 PDF", "点“查看 PDF”，左右滑动翻页。"),
                 cuts=[cut(BOOK, 33.6, 44.6, 1.7)]),
            dict(title="Search and copy the text", chapter="Read and search",
                 detail="Text on the Pages holds every word, so search finds the book by what's in it.",
                 ja=("テキストを検索・コピー", "「ページ内のテキスト」に全文が入るので、内容から検索できます。"),
                 zh=("搜索和拷贝文字", "“页面上的文字”包含全部内容，搜索时按内容就能找到这本书。"),
                 cuts=[cut(BOOK, 44.8, 56.5, 1.8)]),
        ],
        youtube_title="How to scan book pages into a searchable PDF on iPhone | Laterwise guide",
        youtube_intro="Scan pages of a paper book with your iPhone camera. Laterwise captures each page by itself, "
                      "names the book from its barcode, and saves the pages as one PDF whose text you can search and copy.",
        pro_line="Saving a scan's pages together as one PDF is part of Laterwise Pro. Free saves one page per scan.",
        tags=["Laterwise", "book scanner", "scan book pages", "scan to PDF", "searchable PDF", "OCR iPhone",
              "book notes", "document scanner", "iPhone scanner", "iOS 26"],
        hashtags=["Laterwise", "iPhone", "books", "scanner"],
    ),
}


def caption(guide, step, lang):
    """A subtitle: the card's title, a step's words, or the recap, in `lang`."""
    if step is None:
        return {"en": guide["title"], "ja": "あとで使う：" + TITLES_JA[id_of(guide)],
                "zh-Hans": "留一手：" + TITLES_ZH[id_of(guide)]}[lang]
    if step == "outro":
        return {"en": "Laterwise — search “Laterwise” on the App Store.",
                "ja": "あとで使う — App Storeで「あとで使う」を検索。",
                "zh-Hans": "留一手 — 在 App Store 搜索“留一手”。"}[lang]
    if lang == "en":
        return step["title"] + "\n" + step["detail"]
    title, detail = step["ja" if lang == "ja" else "zh"]
    return title + "\n" + detail


def id_of(guide):
    return next(k for k, v in GUIDES.items() if v is guide)


TITLES_JA = {"highlight": "Webページにハイライトする方法", "articles": "記事やPDFを保存してあとで読む方法",
             "compare": "ショップ間で価格を比較する方法", "tracker": "価格を追跡して値下がり通知を受け取る方法",
             "book_scan": "本のページをスキャンして検索できるPDFにする方法"}
TITLES_ZH = {"highlight": "如何高亮网页", "articles": "如何保存文章和 PDF 稍后阅读", "compare": "如何跨店比价",
             "tracker": "如何追踪价格并接收降价提醒", "book_scan": "如何把书页扫描成可搜索的 PDF"}


# The Shorts: 9:16, about 20 to 30 s each. A hook over the payoff, then each step as a
# short line over a quicker cut of the same recordings, and a closing card. Steps:
# (title, cuts[, pro]); a step without cuts holds `still` for its words.
def short_step(title, cuts=None, pro=False, still=None):
    return dict(title=title, cuts=cuts or [], pro=pro, still=still)


SHORTS = {
    "compare": dict(
        hook=("Same watch. 5 shops.", "Which one is cheapest?"),
        hook_cut=cut(SHOP, 46.0, 48.2, 1.0),
        steps=[
            short_step("Share a product from any shop", [cut(SHOP, 3.3, 6.1, 1.3, blur=[blur(4.9, 6.1, LOW_ROW)])]),
            short_step("Tap Buy, then Save", [cut(SHOP, 6.1, 7.8, 1.0)]),
            short_step("Do the same in other shops",
                       [cut(SHOP, 14.6, 23.2, 2.6, blur=[blur(19.0, 20.2, LOW_ROW)]),
                        cut(SHOP, 26.8, 35.0, 2.6, blur=[blur(29.6, 33.0, HIGH_ROW)])]),
            short_step("Laterwise groups them for you", [cut(SHOP, 39.0, 42.6, 1.3)]),
            short_step("Cheapest first", [cut(SHOP, 46.0, 49.0, 0.9)], pro=True),
        ],
        closing="Price comparison is part of Laterwise Pro.",
        sfx={4: "coin"},
        title="Same product, 5 shops: which is cheapest? #Shorts",
        description="Save a product from any shop and Laterwise lists every shop's price, cheapest first. "
                    "Price comparison is part of Laterwise Pro.",
        tags=["Laterwise", "price comparison", "compare prices", "shopping hack", "iPhone app", "Shorts"],
    ),
    "tracker": dict(
        hook=("Your wishlist,", "price-checked every day."),
        hook_cut=cut(TRACK_ON, 0.0, 1.2, 0.6),
        steps=[
            short_step("Save a product from any shop",
                       [cut(TRACK, 4.8, 8.0, 1.4, blur=[blur(6.0, 6.35, (0.6, 0.55, 0.4, 0.35)),
                                                         blur(6.3, 7.65, (0.62, 0.1, 0.38, 0.3))])]),
            short_step("Tap Buy, then Save", [cut(TRACK, 8.0, 9.8, 1.0)]),
            short_step("Turn on Auto Price Watch", [cut(TRACK, 17.0, 23.6, 1.7)], pro=True),
            short_step("See every price change", [cut(TRACK_ON, 1.0, 6.0, 1.1)], pro=True),
            short_step("Get an alert when it drops", pro=True, still=(TRACK_SHOT,)),
        ],
        closing="Auto Price Watch and price-drop alerts are part of Laterwise Pro.",
        sfx={4: "ding"},
        title="Never miss a price drop again #Shorts",
        description="Save a product from any shop, turn on Auto Price Watch, and Laterwise checks the price "
                    "for you and tells you when it drops. Part of Laterwise Pro.",
        tags=["Laterwise", "price tracker", "price drop alert", "deals", "iPhone app", "Shorts"],
    ),
    "highlight": dict(
        hook=("Highlight any web page.", "Find it right where it was."),
        hook_cut=cut(HL, 40.0, 43.6, 1.0),
        steps=[
            short_step("Select text in Safari", [cut(HL, 3.6, 6.6, 1.2)]),
            short_step("Tap a color", [cut(HL, 6.6, 9.8, 1.1)], pro=True),
            short_step("Add as many as you like", [cut(HL, 12.4, 16.8, 1.8)]),
            short_step("All in one place", [cut(HL, 32.0, 36.3, 1.3)]),
            short_step("Open Page: they're all back", [cut(HL, 36.3, 44.3, 1.7)]),
        ],
        closing="Free keeps 3 highlights per page. Pro adds colors and any number.",
        sfx={},
        title="Highlight web pages on iPhone like a real highlighter #Shorts",
        description="Select text in Safari, tap a color, and Laterwise keeps every highlight of a page together. "
                    "Open the page later and they're all back in place. Colors and unlimited highlights are Pro.",
        tags=["Laterwise", "highlight web pages", "Safari", "study tips", "iPhone app", "Shorts"],
    ),
    "articles": dict(
        hook=("Too many tabs?", "Save it. Read it later."),
        hook_cut=cut(ART, 0.3, 2.6, 1.0),
        steps=[
            short_step("Share any article or PDF",
                       [cut(ART, 3.8, 8.1, 1.4, blur=[blur(6.5, 6.75, (0.47, 0.45, 0.53, 0.3)),
                                                       blur(6.7, 8.1, LOW_ROW)])]),
            short_step("Tap Read", [cut(ART, 8.1, 10.6, 1.0)]),
            short_step("Pick when to read it", [cut(ART, 10.6, 14.0, 1.1)]),
            short_step("Title and authors, filled in", [cut(ART, 18.7, 23.0, 1.3)]),
            short_step("Reminded right on time", [cut(ART, 23.0, 26.0, 1.2)]),
        ],
        closing="Free to save, search and sync. Pro: any number of reminders.",
        sfx={4: "ding"},
        title="The read-later app that reminds you to read #Shorts",
        description="Share any article or PDF to Laterwise, tap Read, pick a time, and it reminds you. "
                    "Title, authors and abstract are filled in for you.",
        tags=["Laterwise", "read later", "save articles", "productivity", "iPhone app", "Shorts"],
    ),
    "book_scan": dict(
        hook=("Scan a book.", "Search every word."),
        hook_cut=cut(BOOK, 4.0, 9.0, 1.7),
        steps=[
            short_step("Tap +, Scan Book Pages", [cut(BOOK, 0.3, 3.4, 1.2)], pro=True),
            short_step("Point at each page", [cut(BOOK, 9.0, 19.2, 2.8)]),
            short_step("Scan the barcode", [cut(BOOK, 23.6, 29.6, 1.6)]),
            short_step("Read it as one PDF", [cut(BOOK, 33.6, 40.0, 2.0)]),
            short_step("Search and copy the text", [cut(BOOK, 44.8, 52.0, 2.0)]),
        ],
        closing="Free saves one page per scan. Pro saves every page together.",
        sfx={},
        title="Turn book pages into a searchable PDF #Shorts",
        description="Point your iPhone at a book's pages: Laterwise captures them, names the book from its "
                    "barcode and saves one PDF you can search. Multi-page scans are Pro.",
        tags=["Laterwise", "book scanner", "scan to PDF", "study tips", "iPhone app", "Shorts"],
    ),
}
