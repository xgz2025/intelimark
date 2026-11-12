#!/usr/bin/env python3
#
#  Copyright © 2026 Gaoliang Luo. All rights reserved.
#
#  This software and associated documentation are proprietary
#  and confidential. Unauthorized copying, modification,
#  distribution, or use of this software is strictly prohibited.
#
#  Created by Gaoliang Luo.
#
# App Store listing in seven languages (Chinese both Simplified and Traditional): checks App Store Connect's limits and writes
# the Markdown document.
import sys

TERMS = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
PRIVACY = "https://www.veloworkspaces.com/laterwise/privacy/"

L = {}

L["en"] = dict(
    label="English (U.S.)",
    name="Laterwise: Read Later & Remind",
    subtitle="Price drops, trips, highlights",
    promo={"ios": "Save a page, a ticket or a product in one tap. Laterwise brings it back when it matters: before you fly, when a price drops, right at your highlight.",
           "mac": "Save a page, a ticket or a product in one click. Laterwise brings it back when it matters: before you fly, when a price drops, right at your highlight."},
    keywords={"ios": "bookmark,save,highlighter,article,pdf,paper,tracker,compare,deal,wishlist,flight,ticket,itinerary",
              "mac": "bookmark,manager,save,highlighter,article,pdf,safari,tracker,compare,deal,wishlist,flight,ticket"},
    intro="Save it now. Act on it later.\n\nLaterwise is the read-later app that brings your saves back when they matter. Share a page, a PDF, a ticket or a product from Safari or any app, tap why you're saving it, and Laterwise takes it from there.",
    sections=[
        ("SAVE FROM ANYWHERE", [
            ("ios", "Share from Safari or any app, or copy a link and tap Paste in Later"),
            ("mac", "Share from Safari or any app, use the Laterwise button in Safari, press ⌥⌘S for Quick Capture, or use Services in any app"),
            ("mac", "PDFs from Finder, Preview or Safari, kept and opened again in a click"),
            ("all", "Highlights: select text in Safari and save it. A page's highlights stay together in one item, and each opens right at its place on the page"),
            ("all", "With Pro: any number of highlights per page, in five colors, marked right on the page in Safari and shown there again when you come back (Free keeps 3 per page)"),
            ("all", "Articles and papers: title, authors and abstract, even from a PDF, with math shown as real symbols"),
            ("all", "Tickets and itineraries: flights, trains and shows become trips with their dates and destination"),
            ("all", "Products: name, price and picture from online shops"),
        ]),
        ("COMES BACK WHEN IT MATTERS", [
            ("all", "Reminders before your flight or show: a day before, a few hours before, you choose"),
            ("all", "“Read it” reminders for what you saved to read"),
            ("all", "Weekly Review: a few minutes a week to read, do or let go"),
            ("all", "Next Actions keeps what you've decided to do in one place"),
        ]),
        ("SHOP SMARTER", [
            ("all", "Save the same product from several shops and see them side by side, cheapest first"),
            ("all", "Auto Price Watch checks prices for you and tells you when one drops (Pro)"),
            ("ios", "Scan a price tag in a store to remember the price and the shop"),
        ]),
        ("ORGANIZED FOR YOU", [
            ("all", "Every save knows why you kept it: Read, Buy, Try, Go, Decide, Reference or For someone"),
            ("all", "Smart groups gather related saves, and Briefs sum each group up with next steps (Pro)"),
            ("all", "Search by words or by meaning: titles, notes, highlights and the text in photos and screenshots"),
            ("ios", "Screenshot Rescue sorts the screenshots in Photos: receipts, tickets, products and notes"),
        ]),
        ("PRIVATE BY DESIGN", "Laterwise has no servers and no accounts. Your saves stay on your devices and sync only through your own iCloud. Reading, sorting and search happen on your device, with Apple Intelligence where it's available. No data is collected."),
        ("LATERWISE PRO", "Free always keeps unlimited saving, search, sync and the Weekly Review. Pro adds Auto Price Watch, price comparison, all your highlights together and in color on the page, Moments, Briefs, unlimited smart groups and more."),
    ],
    pro=["Choose a monthly or yearly subscription (the yearly plan starts with a 14-day free trial), or buy Lifetime once.",
         "Payment is charged to your Apple Account when you confirm. Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period. Manage or cancel them in your Apple Account settings."],
    footer=f"Terms of Use: {TERMS}\nPrivacy Policy: {PRIVACY}",
    iap=dict(group="Laterwise Pro",
             monthly=("Laterwise Pro Monthly", "Price Watch, Moments, Briefs and more"),
             yearly=("Laterwise Pro Yearly", "Every Pro feature at the best yearly price"),
             lifetime=("Laterwise Pro Lifetime", "Every Pro feature. Pay once, keep it")),
)

L["zh-Hans"] = dict(
    label="简体中文",
    name="留一手：保存·整理·提醒",
    subtitle="稍后阅读、商品比价、行程提醒",
    promo={"ios": "一键保存网页、PDF、机票和商品。“留一手”会在需要时提醒你：起飞前、降价时，打开就回到你划线的地方。",
           "mac": "一键保存网页、PDF、机票和商品。“留一手”会在需要时提醒你：起飞前、降价时，打开就回到你划线的地方。"},
    keywords={"ios": "收藏,书签,剪藏,网页,链接,高亮,划线,标注,摘录,读书笔记,论文,文章,购物,降价,价格追踪,心愿单,购物清单,机票,火车票,演出,旅行,待办,备忘,截图,稍后读,阅读清单,PDF",
              "mac": "收藏,书签,剪藏,网页,链接,高亮,划线,标注,摘录,读书笔记,论文,文章,购物,降价,价格追踪,心愿单,机票,火车票,演出,旅行,待办,备忘,稍后读,阅读清单,PDF,Mac"},
    intro="现在存下，到时再用。\n\n“留一手”是会在合适时机提醒你的稍后阅读 App。在 Safari 或任意 App 中分享网页、PDF、机票或商品，点一下保存的用意，剩下的交给“留一手”。",
    sections=[
        ("随处保存", [
            ("ios", "在 Safari 或任意 App 中分享；也可以复制链接，在“稍后”中轻点“粘贴”"),
            ("mac", "在 Safari 或任意 App 中分享，使用 Safari 中的“留一手”按钮、⌥⌘S 快速保存，或任意 App 的“服务”菜单"),
            ("mac", "访达、预览或 Safari 中的 PDF：随手保存，一点即可重新打开"),
            ("all", "高亮摘录：在 Safari 中选中文字即可保存。同一网页的高亮集中在一个项目里，每一处打开都直接回到网页上的位置"),
            ("all", "Pro：每页高亮不限数量，五种颜色，直接在 Safari 网页上标记，再次打开时仍会显示（免费版每页 3 处）"),
            ("all", "文章与论文：自动识别标题、作者和摘要，PDF 也可以，数学公式显示为真正的符号"),
            ("all", "机票与行程：机票、火车票和演出票自动变成行程，带上日期和目的地"),
            ("all", "商品：从购物网站保存名称、价格和图片"),
        ]),
        ("到点提醒", [
            ("all", "航班或演出前提醒你：提前一天、提前几小时，由你决定"),
            ("all", "为想读的内容设置“阅读”提醒"),
            ("all", "每周回顾：每周花几分钟，读一读、做一做，或放下"),
            ("all", "“下一步行动”把你决定要做的事集中在一处"),
        ]),
        ("聪明购物", [
            ("all", "同一件商品从几家店保存，自动并排比较，最便宜的排在最前"),
            ("all", "自动价格追踪替你盯价，降价了就通知你（Pro）"),
            ("ios", "在实体店扫描价签，记下价格和店铺"),
        ]),
        ("自动整理", [
            ("all", "每条保存都记得你的用意：阅读、购买、尝试、前往、决定、参考或给某人"),
            ("all", "智能分组归拢相关内容，简报为每组总结要点和下一步（Pro）"),
            ("all", "按关键词或按意思搜索：标题、笔记、高亮，以及照片和截图里的文字"),
            ("ios", "截屏整理：把“照片”中的截屏分门别类：收据、票据、商品和笔记"),
        ]),
        ("隐私至上", "“留一手”没有自己的服务器，也无需注册账号。你保存的内容只留在你的设备上，并仅通过你自己的 iCloud 同步。识别、整理和搜索都在设备上完成（支持时使用 Apple 智能）。我们不收集任何数据。本 App 不提供互联网信息服务，无需 ICP 备案。"),
        ("留一手 Pro", "免费版始终可以无限保存、搜索、同步，并使用每周回顾。Pro 增加自动价格追踪、价格比较、高亮集中保存并在网页上彩色显示、适时提醒、简报、无限智能分组等功能。"),
    ],
    pro=["可选择按月或按年订阅（年度方案先享 14 天免费试用），或一次性购买终身版。",
         "确认购买后将从你的 Apple 账户扣款。订阅会自动续期，除非在当前周期结束前至少 24 小时取消。可在 Apple 账户设置中管理或取消订阅。"],
    footer=f"使用条款：{TERMS}\n隐私政策：{PRIVACY}",
    iap=dict(group="留一手 Pro",
             monthly=("留一手 Pro 月度", "自动价格追踪、适时提醒、简报等全部 Pro 功能"),
             yearly=("留一手 Pro 年度", "全部 Pro 功能，按年订阅更划算"),
             lifetime=("留一手 Pro 终身版", "全部 Pro 功能，一次购买，永久使用")),
)

L["zh-Hant"] = dict(
    label="繁體中文（台灣、香港）",
    name="留一手：儲存·整理·提醒",
    subtitle="稍後閱讀、商品比價、行程提醒",
    promo={"ios": "一鍵儲存網頁、PDF、機票和商品。「留一手」會在需要時提醒你：起飛前、降價時，開啟就回到你劃線的地方。",
           "mac": "一鍵儲存網頁、PDF、機票和商品。「留一手」會在需要時提醒你：起飛前、降價時，開啟就回到你劃線的地方。"},
    keywords={"ios": "收藏,書籤,剪報,網頁,連結,螢光筆,畫重點,劃線,摘錄,讀書筆記,論文,文章,購物,降價,價格追蹤,願望清單,購物清單,機票,高鐵,火車票,演唱會,旅行,待辦,備忘,截圖,閱讀清單,PDF",
              "mac": "收藏,書籤,剪報,網頁,連結,螢光筆,畫重點,劃線,摘錄,讀書筆記,論文,文章,購物,降價,價格追蹤,願望清單,機票,高鐵,火車票,演唱會,旅行,待辦,備忘,閱讀清單,PDF,Mac"},
    intro="現在存下，到時再用。\n\n「留一手」是會在合適時機提醒你的稍後閱讀 App。在 Safari 或任意 App 中分享網頁、PDF、機票或商品，點一下儲存的用意，剩下的交給「留一手」。",
    sections=[
        ("隨處儲存", [
            ("ios", "在 Safari 或任意 App 中分享；也可以複製連結，在「稍後」中輕點「貼上」"),
            ("mac", "在 Safari 或任意 App 中分享，使用 Safari 中的「留一手」按鈕、⌥⌘S 快速儲存，或任意 App 的「服務」選單"),
            ("mac", "Finder、預覽或 Safari 中的 PDF：隨手儲存，一點即可重新開啟"),
            ("all", "重點摘錄：在 Safari 中選中文字即可儲存。同一網頁的重點標記集中在一個項目裡，每一處開啟都直接回到網頁上的位置"),
            ("all", "Pro：每頁重點標記不限數量，五種顏色，直接在 Safari 網頁上標記，再次開啟時仍會顯示（免費版每頁 3 處）"),
            ("all", "文章與論文：自動識別標題、作者和摘要，PDF 也可以，數學公式顯示為真正的符號"),
            ("all", "機票與行程：機票、火車票和演出票自動變成行程，帶上日期和目的地"),
            ("all", "商品：從購物網站儲存名稱、價格和圖片"),
        ]),
        ("到點提醒", [
            ("all", "航班或演出前提醒你：提前一天、提前幾小時，由你決定"),
            ("all", "為想讀的內容設定「閱讀」提醒"),
            ("all", "每週回顧：每週花幾分鐘，讀一讀、做一做，或放下"),
            ("all", "「下一步行動」把你決定要做的事集中在一處"),
        ]),
        ("聰明購物", [
            ("all", "同一件商品從幾家店儲存，自動並排比較，最便宜的排在最前"),
            ("all", "自動價格追蹤替你盯價，降價了就通知你（Pro）"),
            ("ios", "在實體店掃描價籤，記下價格和商店"),
        ]),
        ("自動整理", [
            ("all", "每條儲存都記得你的用意：閱讀、購買、嘗試、前往、決定、參考或給某人"),
            ("all", "智慧分組歸攏相關內容，簡報為每組總結要點和下一步（Pro）"),
            ("all", "按關鍵詞或按意思搜尋：標題、筆記、重點標記，以及照片和截圖裡的文字"),
            ("ios", "截圖整理：把「照片」中的截圖分門別類：收據、票據、商品和筆記"),
        ]),
        ("隱私至上", "「留一手」沒有自己的伺服器，也無需註冊帳號。你儲存的內容只留在你的裝置上，並僅透過你自己的 iCloud 同步。識別、整理和搜尋都在裝置上完成（支援時使用 Apple Intelligence）。我們不收集任何資料。"),
        ("留一手 Pro", "免費版始終可以無限儲存、搜尋、同步，並使用每週回顧。Pro 增加自動價格追蹤、價格比較、重點標記集中儲存並在網頁上彩色顯示、適時提醒、簡報、無限智慧分組等功能。"),
    ],
    pro=["可選擇按月或按年訂閱（年度方案先享 14 天免費試用），或一次性購買終身版。",
         "確認購買後將從你的 Apple 帳號扣款。訂閱會自動續期，除非在當前週期結束前至少 24 小時取消。可在 Apple 帳號設定中管理或取消訂閱。"],
    footer=f"使用條款：{TERMS}\n隱私政策：{PRIVACY}",
    iap=dict(group="留一手 Pro",
             monthly=("留一手 Pro 月度", "自動價格追蹤、適時提醒、簡報等全部 Pro 功能"),
             yearly=("留一手 Pro 年度", "全部 Pro 功能，按年訂閱更划算"),
             lifetime=("留一手 Pro 終身版", "全部 Pro 功能，一次購買，永久使用")),
)


L["ja"] = dict(
    label="日本語",
    name="あとで使う：保存・整理・通知",
    subtitle="あとで読む・値下がり・旅の通知",
    promo={"ios": "Web ページ、PDF、航空券、商品をワンタップで保存。出発前に、値下がりした時に、ハイライトした場所へ。ちょうどいい時に「あとで使う」がお知らせします。",
           "mac": "Web ページ、PDF、航空券、商品をワンクリックで保存。出発前に、値下がりした時に、ハイライトした場所へ。ちょうどいい時に「あとで使う」がお知らせします。"},
    keywords={"ios": "ブックマーク,保存,リンク,記事,論文,PDF,ハイライト,マーカー,クリップ,価格,比較,値下げ,セール,ほしいもの,買い物,航空券,チケット,旅程,旅行,リマインダー,スクショ,メモ",
              "mac": "ブックマーク,保存,リンク,記事,論文,PDF,ハイライト,マーカー,クリップ,価格,比較,値下げ,セール,ほしいもの,買い物,航空券,チケット,旅程,旅行,リマインダー,Mac,メモ"},
    intro="いま保存して、あとで使う。\n\n「あとで使う」は、保存したものをちょうどいい時に届けてくれる“あとで読む”アプリです。Safari やほかのアプリから Web ページ、PDF、航空券、商品を共有して、保存する理由をタップするだけ。あとはおまかせください。",
    sections=[
        ("どこからでも保存", [
            ("ios", "Safari やどのアプリからでも共有。リンクをコピーして「あとで」で「ペースト」をタップしても保存できます"),
            ("mac", "Safari やどのアプリからでも共有。Safari の「あとで使う」ボタン、⌥⌘S のクイックキャプチャ、各アプリの「サービス」からも"),
            ("mac", "Finder・プレビュー・Safari の PDF も保存。クリックひとつでまた開けます"),
            ("all", "ハイライト：Safari でテキストを選んで保存。同じページのハイライトは1つの項目にまとまり、どれを開いてもページのその位置に戻ります"),
            ("all", "Pro なら：1ページのハイライトは無制限、5色から選べ、Safari のページ上で直接マーク。次に開いた時もページに表示されます（無料版は1ページ3件まで）"),
            ("all", "記事と論文：タイトル、著者、概要を自動で。PDF でも OK、数式は正しい記号で表示"),
            ("all", "チケットと旅程：航空券、列車、公演のチケットが、日付と行き先つきの予定に"),
            ("all", "商品：ネットショップから商品名、価格、写真を保存"),
        ]),
        ("必要な時に戻ってくる", [
            ("all", "フライトや公演の前にお知らせ：前日、数時間前など自由に設定"),
            ("all", "読みたいものには「読む」リマインダーを"),
            ("all", "週次レビュー：週に数分、読む・やる・手放すを決めるだけ"),
            ("all", "「次のアクション」で、やると決めたことをひとまとめに"),
        ]),
        ("かしこく買い物", [
            ("all", "同じ商品を複数のショップから保存すると、安い順に並べて比較"),
            ("all", "自動価格チェックが値下がりをお知らせ（Pro）"),
            ("ios", "店頭の値札をスキャンして、価格とお店を記録"),
        ]),
        ("自動で整理", [
            ("all", "保存した理由を覚えています：読む・買う・試す・行く・決める・参考・誰かのために"),
            ("all", "スマートグループが関連する保存をまとめ、ブリーフが要点と次の一手を整理（Pro）"),
            ("all", "キーワードでも意味でも検索：タイトル、メモ、ハイライト、写真やスクショ内の文字まで"),
            ("ios", "スクリーンショット整理：写真アプリのスクショを、レシート・チケット・商品・メモに分類"),
        ]),
        ("プライバシー重視", "「あとで使う」には独自のサーバーもアカウントもありません。保存したものはお使いのデバイスに保管され、ご自身の iCloud を通じてのみ同期されます。読み取り・整理・検索はデバイス上で行われます（対応デバイスでは Apple Intelligence を使用）。データは一切収集しません。"),
        ("あとで使う Pro", "無料版でも、保存・検索・同期と週次レビューはずっと無制限。Pro では自動価格チェック、価格比較、ハイライトのまとめ保存とページ上のカラー表示、モーメント、ブリーフ、無制限のスマートグループなどが使えます。"),
    ],
    pro=["月額または年額のサブスクリプション（年額プランは 14 日間の無料トライアル付き）、または買い切りの Lifetime から選べます。",
         "お支払いは購入確認時に Apple アカウントに請求されます。サブスクリプションは、現在の期間が終了する 24 時間前までにキャンセルしない限り自動更新されます。管理・キャンセルは Apple アカウントの設定から行えます。"],
    footer=f"利用規約：{TERMS}\nプライバシーポリシー：{PRIVACY}",
    iap=dict(group="あとで使う Pro",
             monthly=("あとで使う Pro 月額", "自動価格チェック・モーメント・ブリーフなど"),
             yearly=("あとで使う Pro 年額", "すべての Pro 機能を、おトクな年額で"),
             lifetime=("あとで使う Pro 買い切り", "すべての Pro 機能を、一度の購入でずっと")),
)

L["de"] = dict(
    label="Deutsch",
    name="Laterwise: Später lesen",
    subtitle="Preisalarm, Tickets, Erinnern",
    promo={"ios": "Seiten, Tickets und Produkte mit einem Tipp sichern. Laterwise bringt sie zurück, wenn es zählt: vor dem Abflug, wenn ein Preis fällt, direkt an deiner Markierung.",
           "mac": "Seiten, Tickets und Produkte mit einem Klick sichern. Laterwise bringt sie zurück, wenn es zählt: vor dem Abflug, wenn ein Preis fällt, direkt an deiner Markierung."},
    keywords={"ios": "lesezeichen,merkliste,speichern,artikel,pdf,markierung,textmarker,preis,vergleich,wunschliste,flug",
              "mac": "lesezeichen,merkliste,speichern,artikel,pdf,markierung,textmarker,preis,vergleich,wunschliste,safari"},
    intro="Jetzt sichern, später erledigen.\n\nLaterwise ist die Später-lesen-App, die deine gesicherten Inhalte genau dann zurückbringt, wenn es zählt. Teile eine Seite, ein PDF, ein Ticket oder ein Produkt aus Safari oder einer anderen App, tippe an, warum du es sicherst, und Laterwise kümmert sich um den Rest.",
    sections=[
        ("VON ÜBERALL SICHERN", [
            ("ios", "Teilen aus Safari oder jeder App, oder einen Link kopieren und in „Später“ auf „Einsetzen“ tippen"),
            ("mac", "Teilen aus Safari oder jeder App, mit der Laterwise-Taste in Safari, mit ⌥⌘S für die Schnellerfassung oder über die Dienste jeder App"),
            ("mac", "PDFs aus dem Finder, aus Vorschau oder Safari: gesichert und mit einem Klick wieder geöffnet"),
            ("all", "Markierungen: Text in Safari auswählen und sichern. Alle Markierungen einer Seite bleiben in einem Objekt, und jede öffnet sich genau an ihrer Stelle auf der Seite"),
            ("all", "Mit Pro: beliebig viele Markierungen pro Seite, in fünf Farben, direkt auf der Seite in Safari gesetzt und beim nächsten Besuch wieder angezeigt (Free behält 3 pro Seite)"),
            ("all", "Artikel und Fachartikel: Titel, Autoren und Zusammenfassung, sogar aus PDFs, Formeln als echte Symbole"),
            ("all", "Tickets und Reisepläne: Flüge, Züge und Veranstaltungen werden zu Reisen mit Datum und Ziel"),
            ("all", "Produkte: Name, Preis und Bild aus Onlineshops"),
        ]),
        ("KOMMT ZURÜCK, WENN ES ZÄHLT", [
            ("all", "Erinnerungen vor deinem Flug oder Konzert: einen Tag vorher, ein paar Stunden vorher, ganz wie du willst"),
            ("all", "„Lesen“-Erinnerungen für alles, was du lesen willst"),
            ("all", "Wochenrückblick: ein paar Minuten pro Woche zum Lesen, Erledigen oder Loslassen"),
            ("all", "„Nächste Schritte“ sammelt, was du dir vorgenommen hast"),
        ]),
        ("CLEVERER EINKAUFEN", [
            ("all", "Sichere dasselbe Produkt aus mehreren Shops und sieh sie nebeneinander, das günstigste zuerst"),
            ("all", "Die automatische Preisbeobachtung prüft Preise für dich und meldet, wenn einer fällt (Pro)"),
            ("ios", "Scanne ein Preisschild im Laden, um Preis und Geschäft festzuhalten"),
        ]),
        ("ORGANISIERT SICH SELBST", [
            ("all", "Alles weiß, warum du es gesichert hast: Lesen, Kaufen, Ausprobieren, Hingehen, Entscheiden, Nachschlagen oder Für jemanden"),
            ("all", "Intelligente Gruppen bündeln Zusammengehöriges, Briefings fassen jede Gruppe mit nächsten Schritten zusammen (Pro)"),
            ("all", "Suche nach Wörtern oder nach Bedeutung: Titel, Notizen, Markierungen und Text in Fotos und Screenshots"),
            ("ios", "Bildschirmfotos aufräumen: sortiert die Bildschirmfotos in Fotos nach Belegen, Tickets, Produkten und Notizen"),
        ]),
        ("PRIVAT VON ANFANG AN", "Laterwise hat keine Server und keine Accounts. Deine Inhalte bleiben auf deinen Geräten und werden nur über dein eigenes iCloud synchronisiert. Erkennen, Ordnen und Suchen passieren auf dem Gerät, mit Apple Intelligence, wo verfügbar. Es werden keine Daten erfasst."),
        ("LATERWISE PRO", "Kostenlos bleiben immer: unbegrenztes Sichern, Suche, Synchronisierung und der Wochenrückblick. Pro bietet automatische Preisbeobachtung, Preisvergleich, alle Markierungen beisammen und farbig auf der Seite, Momente, Briefings, unbegrenzte intelligente Gruppen und mehr."),
    ],
    pro=["Wähle ein Monats- oder Jahresabo (das Jahresabo beginnt mit 14 Tagen gratis) oder kaufe Lifetime einmalig.",
         "Die Zahlung wird bei Bestätigung über deinen Apple Account abgerechnet. Abos verlängern sich automatisch, sofern sie nicht mindestens 24 Stunden vor Ende des aktuellen Zeitraums gekündigt werden. Verwalten oder kündigen kannst du sie in den Einstellungen deines Apple Accounts."],
    footer=f"Nutzungsbedingungen: {TERMS}\nDatenschutzrichtlinie: {PRIVACY}",
    iap=dict(group="Laterwise Pro",
             monthly=("Laterwise Pro Monatlich", "Preisbeobachtung, Momente, Briefings & mehr"),
             yearly=("Laterwise Pro Jährlich", "Alle Pro-Funktionen zum besten Jahrespreis"),
             lifetime=("Laterwise Pro Lifetime", "Alle Pro-Funktionen, einmal zahlen")),
)

L["fr"] = dict(
    label="Français",
    name="Laterwise : À lire plus tard",
    subtitle="Alerte prix, voyages, rappels",
    promo={"ios": "Enregistrez une page, un billet ou un produit d’un geste. Laterwise vous les ramène au bon moment : avant le vol, quand un prix baisse, pile à votre surlignage.",
           "mac": "Enregistrez une page, un billet ou un produit d’un clic. Laterwise vous les ramène au bon moment : avant le vol, quand un prix baisse, pile à votre surlignage."},
    keywords={"ios": "favoris,signet,enregistrer,lien,article,pdf,surligner,comparateur,envies,vol,billet,itinéraire,mémo",
              "mac": "favoris,signet,enregistrer,lien,article,pdf,surligner,comparateur,envies,vol,billet,safari,mémo"},
    intro="Enregistrez maintenant, agissez plus tard.\n\nLaterwise est l’app « à lire plus tard » qui vous ramène vos enregistrements au bon moment. Partagez une page, un PDF, un billet ou un produit depuis Safari ou n’importe quelle app, touchez la raison de l’enregistrement, et Laterwise s’occupe du reste.",
    sections=[
        ("ENREGISTREZ DE PARTOUT", [
            ("ios", "Partagez depuis Safari ou n’importe quelle app, ou copiez un lien et touchez Coller dans Plus tard"),
            ("mac", "Partagez depuis Safari ou n’importe quelle app, avec le bouton Laterwise dans Safari, ⌥⌘S pour la capture rapide ou les Services de chaque app"),
            ("mac", "PDF du Finder, d’Aperçu ou de Safari : gardés et rouverts d’un clic"),
            ("all", "Surlignages : sélectionnez du texte dans Safari et enregistrez-le. Les surlignages d’une page restent réunis dans un seul élément, et chacun s’ouvre pile à sa place sur la page"),
            ("all", "Avec Pro : autant de surlignages que vous voulez par page, en cinq couleurs, posés directement sur la page dans Safari et affichés de nouveau à votre retour (la version gratuite en garde 3 par page)"),
            ("all", "Articles et publications : titre, auteurs et résumé, même depuis un PDF, avec les formules en vrais symboles"),
            ("all", "Billets et itinéraires : vols, trains et spectacles deviennent des voyages avec leurs dates et leur destination"),
            ("all", "Produits : nom, prix et photo depuis les boutiques en ligne"),
        ]),
        ("REVIENT AU BON MOMENT", [
            ("all", "Des rappels avant votre vol ou votre spectacle : la veille, quelques heures avant, à vous de choisir"),
            ("all", "Des rappels « Le lire » pour ce que vous voulez lire"),
            ("all", "Revue hebdomadaire : quelques minutes par semaine pour lire, faire ou laisser filer"),
            ("all", "Prochaines actions réunit ce que vous avez décidé de faire"),
        ]),
        ("ACHETEZ MALIN", [
            ("all", "Enregistrez le même produit depuis plusieurs boutiques et comparez-les côte à côte, le moins cher en premier"),
            ("all", "Le suivi auto des prix les surveille pour vous et vous prévient dès qu’un prix baisse (Pro)"),
            ("ios", "Scannez une étiquette en magasin pour garder le prix et la boutique"),
        ]),
        ("S’ORGANISE TOUT SEUL", [
            ("all", "Chaque enregistrement sait pourquoi vous l’avez gardé : Lire, Acheter, Essayer, Y aller, Décider, Référence ou Pour quelqu’un"),
            ("all", "Les groupes intelligents rassemblent ce qui va ensemble, et les synthèses résument chaque groupe avec les prochaines étapes (Pro)"),
            ("all", "Recherchez par mots ou par sens : titres, notes, surlignages et texte des photos et captures d’écran"),
            ("ios", "Tri des captures d’écran : range celles de Photos en reçus, billets, produits et notes"),
        ]),
        ("CONFIDENTIEL PAR NATURE", "Laterwise n’a ni serveur ni compte. Vos enregistrements restent sur vos appareils et se synchronisent uniquement via votre propre iCloud. L’analyse, le tri et la recherche se font sur l’appareil, avec Apple Intelligence quand elle est disponible. Aucune donnée n’est collectée."),
        ("LATERWISE PRO", "La version gratuite garde toujours l’enregistrement illimité, la recherche, la synchronisation et la revue hebdomadaire. Pro ajoute le suivi auto des prix, la comparaison des prix, tous vos surlignages réunis et en couleur sur la page, les Moments, les synthèses, les groupes intelligents illimités et plus encore."),
    ],
    pro=["Abonnement mensuel ou annuel (l’annuel commence par 14 jours d’essai gratuit), ou achat unique à vie (Lifetime).",
         "Le paiement est débité de votre compte Apple à la confirmation. L’abonnement se renouvelle automatiquement sauf annulation au moins 24 heures avant la fin de la période en cours. Gérez-le ou annulez-le dans les réglages de votre compte Apple."],
    footer=f"Conditions d’utilisation : {TERMS}\nPolitique de confidentialité : {PRIVACY}",
    iap=dict(group="Laterwise Pro",
             monthly=("Laterwise Pro Mensuel", "Suivi des prix, Moments, synthèses et plus"),
             yearly=("Laterwise Pro Annuel", "Toutes les fonctions Pro au meilleur prix"),
             lifetime=("Laterwise Pro À vie", "Toutes les fonctions Pro, payées une fois")),
)

L["es"] = dict(
    label="Español (España y México)",
    name="Laterwise: Leer más tarde",
    subtitle="Alertas de precio y viajes",
    promo={"ios": "Guarda una página, un billete o un producto con un toque. Laterwise te lo devuelve cuando importa: antes de volar, cuando baja un precio, justo en tu resaltado.",
           "mac": "Guarda una página, un billete o un producto con un clic. Laterwise te lo devuelve cuando importa: antes de volar, cuando baja un precio, justo en tu resaltado."},
    keywords={"ios": "marcadores,guardar,enlace,artículo,pdf,resaltar,comparar,ofertas,vuelo,billete,boleto,recordatorio",
              "mac": "marcadores,guardar,enlace,artículo,pdf,resaltar,comparar,ofertas,vuelo,billete,safari,recordatorio"},
    intro="Guárdalo ahora. Úsalo después.\n\nLaterwise es la app para leer más tarde que te devuelve lo que guardas justo cuando importa. Comparte una página, un PDF, un billete o un producto desde Safari o cualquier app, toca por qué lo guardas y Laterwise se encarga del resto.",
    sections=[
        ("GUARDA DESDE CUALQUIER LUGAR", [
            ("ios", "Comparte desde Safari o cualquier app, o copia un enlace y toca Pegar en Más tarde"),
            ("mac", "Comparte desde Safari o cualquier app, con el botón de Laterwise en Safari, ⌥⌘S para la captura rápida o los Servicios de cualquier app"),
            ("mac", "PDF del Finder, Vista Previa o Safari: guardados y abiertos de nuevo con un clic"),
            ("all", "Resaltados: selecciona texto en Safari y guárdalo. Los resaltados de una página quedan juntos en un solo elemento, y cada uno se abre justo en su lugar de la página"),
            ("all", "Con Pro: resaltados ilimitados por página, en cinco colores, marcados directamente en la página en Safari y visibles de nuevo cuando vuelves (la versión gratuita mantiene 3 por página)"),
            ("all", "Artículos y papers: título, autores y resumen, incluso desde un PDF, con las fórmulas como símbolos reales"),
            ("all", "Billetes e itinerarios: vuelos, trenes y espectáculos se convierten en viajes con su fecha y destino"),
            ("all", "Productos: nombre, precio y foto de tiendas online"),
        ]),
        ("VUELVE CUANDO IMPORTA", [
            ("all", "Recordatorios antes de tu vuelo o espectáculo: un día antes, unas horas antes, tú eliges"),
            ("all", "Recordatorios «Leerlo» para lo que quieres leer"),
            ("all", "Revisión semanal: unos minutos a la semana para leer, hacer o dejar ir"),
            ("all", "Próximas acciones reúne lo que decidiste hacer"),
        ]),
        ("COMPRA CON CABEZA", [
            ("all", "Guarda el mismo producto de varias tiendas y compáralos lado a lado, el más barato primero"),
            ("all", "El seguimiento automático de precios los revisa por ti y te avisa cuando uno baja (Pro)"),
            ("ios", "Escanea una etiqueta de precio en la tienda para recordar el precio y el lugar"),
        ]),
        ("SE ORGANIZA SOLO", [
            ("all", "Todo recuerda por qué lo guardaste: Leer, Comprar, Probar, Ir, Decidir, Referencia o Para alguien"),
            ("all", "Los grupos inteligentes reúnen lo relacionado y los Resúmenes condensan cada grupo con los próximos pasos (Pro)"),
            ("all", "Busca por palabras o por significado: títulos, notas, resaltados y el texto de fotos y capturas"),
            ("ios", "Ordena las capturas de pantalla de Fotos: recibos, billetes, productos y notas"),
        ]),
        ("PRIVADO POR DISEÑO", "Laterwise no tiene servidores ni cuentas. Lo que guardas se queda en tus dispositivos y se sincroniza solo a través de tu propio iCloud. El análisis, la organización y la búsqueda se hacen en el dispositivo, con Apple Intelligence cuando está disponible. No se recopila ningún dato."),
        ("LATERWISE PRO", "La versión gratuita mantiene siempre guardado ilimitado, búsqueda, sincronización y la Revisión semanal. Pro añade seguimiento automático de precios, comparación de precios, todos tus resaltados juntos y en color en la página, Momentos, Resúmenes, grupos inteligentes ilimitados y más."),
    ],
    pro=["Elige una suscripción mensual o anual (la anual empieza con 14 días de prueba gratis) o una compra única de por vida (Lifetime).",
         "El pago se carga a tu cuenta de Apple al confirmar. La suscripción se renueva automáticamente salvo que se cancele al menos 24 horas antes del final del periodo actual. Gestiónala o cancélala en los ajustes de tu cuenta de Apple."],
    footer=f"Condiciones de uso: {TERMS}\nPolítica de privacidad: {PRIVACY}",
    iap=dict(group="Laterwise Pro",
             monthly=("Laterwise Pro Mensual", "Seguimiento de precios, Momentos y más"),
             yearly=("Laterwise Pro Anual", "Todas las funciones Pro al mejor precio"),
             lifetime=("Laterwise Pro de por vida", "Todas las funciones Pro con un solo pago")),
)


def description(lang, platform):
    d = L[lang]
    parts = [d["intro"]]
    for heading, body in d["sections"]:
        if isinstance(body, str):
            text = body
            if heading == d["sections"][-1][0]:
                text += "\n" + "\n".join("• " + line for line in d["pro"])
            parts.append(f"{heading}\n{text}")
        else:
            lines = [f"• {t}" for p, t in body if p in ("all", platform)]
            parts.append(heading + "\n" + "\n".join(lines))
    parts.append(d["footer"])
    return "\n\n".join(parts)


# What's New, for the version being submitted: each line for both platforms ("all") or
# one ("ios": Safari's Share on iPhone and iPad, which the Mac's never lost the link of).
VERSION = "1.0.1"
WHATS_NEW = {
    "en": [
        ("all", "Laterwise now speaks Traditional Chinese."),
        ("all", "Airline e-tickets and booking confirmations are read leg by leg — even PDFs that are pictures of their pages — plus more itinerary layouts and 12306 order screenshots."),
        ("all", "Smarter trip reminders: before you set off and before your return, not before every connection."),
        ("all", "Shopping in Japan: Amazon.co.jp, Rakuten, Yahoo! Shopping, LOHACO, Mercari, Yodobashi and more, with prices in yen."),
        ("all", "Another size or colour of a product is saved as its own item, so you can track both."),
        ("ios", "Share › Laterwise in Safari keeps the page's link more reliably."),
        ("all", "Concert and event tickets are read too, plus many smaller fixes."),
    ],
    "zh-Hans": [
        ("all", "新增繁体中文。"),
        ("all", "按航段读取航空公司的电子客票和预订确认单，连只有图片的 PDF 也能识别；支持更多行程单格式和 12306 订单截图。"),
        ("all", "行程提醒更贴心：只在出发前和返程前提醒，不再每次转机都提醒。"),
        ("all", "支持日本网店：Amazon.co.jp、乐天、Yahoo! 购物、LOHACO、Mercari、友都八喜等，价格以日元显示。"),
        ("all", "同一商品的不同容量或颜色会分别保存，两个都能追踪价格。"),
        ("ios", "从 Safari 分享到“留一手”时，更可靠地保存网页链接。"),
        ("all", "还能识别演唱会和活动门票，并修复了多处问题。"),
    ],
    "zh-Hant": [
        ("all", "新增繁體中文。"),
        ("all", "按航段讀取航空公司的電子機票與訂位確認單，連只有圖片的 PDF 也能辨識；支援更多行程單格式與 12306 訂單截圖。"),
        ("all", "行程提醒更貼心：只在出發前與回程前提醒，不再每次轉機都提醒。"),
        ("all", "支援日本網店：Amazon.co.jp、樂天、Yahoo! 購物、LOHACO、Mercari、友都八喜等，價格以日圓顯示。"),
        ("all", "同一商品的不同容量或顏色會分別儲存，兩者都能追蹤價格。"),
        ("ios", "從 Safari 分享到「留一手」時，更可靠地儲存網頁連結。"),
        ("all", "也能辨識演唱會與活動門票，並修正了多項問題。"),
    ],
    "ja": [
        ("all", "繁体字中国語に対応しました。"),
        ("all", "航空会社のeチケットや予約確認書を区間ごとに読み取ります。画像だけのPDFにも対応し、さらに多くの旅程表や12306の注文画面のスクリーンショットも読み取れます。"),
        ("all", "旅のお知らせがよりスマートに：乗り継ぎごとではなく、出発前と帰りの出発前にお知らせします。"),
        ("all", "日本のショップに対応：Amazon.co.jp、楽天市場、Yahoo!ショッピング、LOHACO、メルカリ、ヨドバシなど。価格は円で表示されます。"),
        ("all", "同じ商品の別の容量やカラーは別のアイテムとして保存され、両方の価格を追えます。"),
        ("ios", "Safariの「共有」から「あとで使う」に保存する時、ページのリンクをより確実に保存します。"),
        ("all", "コンサートやイベントのチケットも読み取れるようになったほか、さまざまな不具合を修正しました。"),
    ],
    "de": [
        ("all", "Laterwise spricht jetzt auch traditionelles Chinesisch."),
        ("all", "E-Tickets und Buchungsbestätigungen von Airlines werden Flug für Flug gelesen – auch PDFs, die nur aus Bildern bestehen –, dazu weitere Reiseplan-Formate und Bestellungen von 12306."),
        ("all", "Klügere Reiseerinnerungen: vor dem Abflug und vor der Rückreise, nicht vor jedem Umstieg."),
        ("all", "Japanische Shops: Amazon.co.jp, Rakuten, Yahoo! Shopping, LOHACO, Mercari, Yodobashi und mehr, mit Preisen in Yen."),
        ("all", "Eine andere Größe oder Farbe eines Produkts wird als eigenes Objekt gesichert – so verfolgst du beide."),
        ("ios", "Teilen › Laterwise in Safari behält den Link der Seite zuverlässiger."),
        ("all", "Auch Konzert- und Eventtickets werden erkannt, dazu viele kleinere Verbesserungen."),
    ],
    "fr": [
        ("all", "Laterwise parle désormais chinois traditionnel."),
        ("all", "Les billets électroniques et confirmations de réservation des compagnies aériennes sont lus vol par vol, même les PDF qui ne sont que des images, ainsi que d’autres formats d’itinéraires et les commandes 12306."),
        ("all", "Des rappels de voyage plus malins : avant le départ et avant le retour, pas avant chaque correspondance."),
        ("all", "Boutiques japonaises : Amazon.co.jp, Rakuten, Yahoo! Shopping, LOHACO, Mercari, Yodobashi et d’autres, avec les prix en yens."),
        ("all", "Une autre capacité ou couleur d’un produit est enregistrée à part, pour suivre les deux."),
        ("ios", "Partager › Laterwise dans Safari conserve plus sûrement le lien de la page."),
        ("all", "Les billets de concert et d’événement sont aussi reconnus, et de nombreuses petites corrections."),
    ],
    "es": [
        ("all", "Laterwise ya está en chino tradicional."),
        ("all", "Lee los billetes electrónicos y confirmaciones de reserva de las aerolíneas vuelo a vuelo, incluso PDF que solo son imágenes, además de más formatos de itinerario y pedidos de 12306."),
        ("all", "Recordatorios de viaje más inteligentes: antes de salir y antes de volver, no antes de cada escala."),
        ("all", "Tiendas japonesas: Amazon.co.jp, Rakuten, Yahoo! Shopping, LOHACO, Mercari, Yodobashi y más, con precios en yenes."),
        ("all", "Otra capacidad o color de un producto se guarda como un elemento propio, para seguir ambos."),
        ("ios", "Compartir › Laterwise en Safari conserva el enlace de la página de forma más fiable."),
        ("all", "También reconoce entradas de conciertos y eventos, y muchas pequeñas correcciones."),
    ],
}


def whats_new(lang, platform):
    return "\n".join("• " + text for where, text in WHATS_NEW[lang] if where in ("all", platform))


LIMITS = dict(name=30, subtitle=30, promo=170, keywords=100, description=4000, whats_new=4000, iap_name=30, iap_desc=45)
problems = []
for lang, d in L.items():
    for field in ("name", "subtitle"):
        if len(d[field]) > LIMITS[field]:
            problems.append(f"{lang} {field} {len(d[field])}")
    for platform in ("ios", "mac"):
        if len(d["promo"][platform]) > LIMITS["promo"]:
            problems.append(f"{lang} promo {platform} {len(d['promo'][platform])}")
        k = d["keywords"][platform]
        if len(k) > LIMITS["keywords"] or ", " in k:
            problems.append(f"{lang} keywords {platform} {len(k)}")
        if len(description(lang, platform)) > LIMITS["description"]:
            problems.append(f"{lang} description {platform}")
        if lang not in WHATS_NEW:
            problems.append(f"{lang} has no What's New")
        elif len(whats_new(lang, platform)) > LIMITS["whats_new"]:
            problems.append(f"{lang} whats_new {platform}")
    for key in ("monthly", "yearly", "lifetime"):
        n, s = d["iap"][key]
        if len(n) > LIMITS["iap_name"] or len(s) > LIMITS["iap_desc"]:
            problems.append(f"{lang} iap {key} {len(n)} {len(s)}")

if __name__ == "__main__":
    for lang, d in L.items():
        print(lang, "name", len(d["name"]), "sub", len(d["subtitle"]),
              "promo", len(d["promo"]["ios"]), "kw", len(d["keywords"]["ios"]), len(d["keywords"]["mac"]),
              "desc", len(description(lang, "ios")), len(description(lang, "mac")),
              "iap", [(len(d["iap"][k][0]), len(d["iap"][k][1])) for k in ("monthly", "yearly", "lifetime")])
    print("PROBLEMS:", problems or "none")
