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
    name="Laterwise: Read Later Offline",
    subtitle="Highlights & price drop alerts",
    promo={"ios": "New: read saved articles offline in a clean, ad-free Reader, papers and formulas included. Highlight as you read. Scan book pages into clean PDF or Markdown.",
           "mac": "New: read saved articles offline in a clean Reader, full screen if you like, formulas included. Highlight as you read. Know when a sold-out item is back (Pro)."},
    keywords={"ios": "bookmark,article,save,reader,pdf,paper,scan,book,markdown,tracker,compare,deal,restock,wishlist",
              "mac": "bookmark,article,save,reader,pdf,paper,safari,markdown,tracker,compare,deal,restock,wishlist,trip"},
    intro={"ios": "The read-later app that works offline and keeps your highlights.\n\nSave articles, papers and PDFs from Safari or any app, and read them anywhere in a clean, ad-free Reader, even on a plane. Highlight as you read; with Pro, your highlights also show on the page in Safari. Laterwise also turns book pages into clean PDF or Markdown, and with Pro tells you when something you saved drops in price or is back in stock.",
           "mac": "The read-later app that works offline and keeps your highlights.\n\nSave articles, papers and PDFs from Safari or any app, and read them anywhere in a clean, ad-free Reader, in its own window or full screen. Highlight as you read; with Pro, your highlights also show on the page in Safari. With Pro, Laterwise also tells you when something you saved drops in price or is back in stock."},
    sections=[
        ("READ ANYWHERE, EVEN OFFLINE", [
            ("all", "Saved articles open in a clean Reader without ads, on a train or a plane, and saved PDFs open offline too"),
            ("all", "Made for papers: formulas, numbered equations and tables laid out cleanly at any text size, with the time left to read"),
            ("mac", "The Reader opens in its own window, to resize or make full screen"),
            ("all", "Choose the font, theme and line width; Offline Copies in Settings shows what each copy takes"),
            ("all", "With Pro: copies kept up to date as pages change, and kept in iCloud on all your devices"),
        ]),
        ("HIGHLIGHT ONCE, FIND IT AGAIN", [
            ("all", "Highlight as you read in the Reader, and tap a highlight to jump back to it"),
            ("all", "Highlights: select text in Safari and save it. A page's highlights stay together in one item, and each opens right at its place on the page"),
            ("all", "With Pro: any number of highlights per page, in five colors, marked right on the page in Safari and shown there again when you come back (Free keeps 3 per page)"),
        ]),
        ("SHOP SMARTER", [
            ("all", "Save the same product from several shops and see them side by side, cheapest first"),
            ("all", "Auto Price Watch checks prices for you and tells you when one drops (Pro)"),
            ("all", "Back in stock: know as soon as a sold-out product can be bought again (Pro)"),
            ("ios", "The Watching widget keeps today's prices on your Home Screen and Lock Screen (Pro)"),
            ("mac", "The Watching widget keeps today's prices on your desktop (Pro)"),
            ("ios", "Scan a price tag in a store to remember the price and the shop"),
        ]),
        ("BOOK PAGES, READY TO USE", [
            ("ios", "Book pages: scan them and their text is kept and searchable; export it as a clean PDF or Markdown (several pages per scan with Pro)"),
        ]),
        ("SAVE FROM ANYWHERE", [
            ("ios", "Share from Safari or any app, or copy a link and tap Paste in Later"),
            ("mac", "Share from Safari or any app, use the Laterwise button in Safari, press ⌥⌘S for Quick Capture, or use Services in any app"),
            ("mac", "PDFs from Finder, Preview or Safari, kept and opened again in a click"),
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
        ("ORGANIZED FOR YOU", [
            ("all", "Every save knows why you kept it: Read, Buy, Try, Go, Decide, Reference or For someone"),
            ("all", "Smart groups gather related saves, and Briefs sum each group up with next steps (Pro)"),
            ("all", "Search by words or by meaning: titles, notes, highlights and the text in photos and screenshots"),
            ("ios", "Screenshot Rescue sorts the screenshots in Photos: receipts, tickets, products and notes"),
        ]),
        ("PRIVATE BY DESIGN", "Laterwise has no servers and no accounts. Your saves stay on your devices and sync only through your own iCloud. Reading, sorting and search happen on your device, with Apple Intelligence where it's available. No data is collected."),
        ("LATERWISE PRO", "Free always keeps unlimited saving, search, sync, offline reading and the Weekly Review. Pro adds Auto Price Watch, back-in-stock alerts, the Watching widget, price comparison, saved articles kept up to date and in iCloud, all your highlights together and in color on the page, Moments, Briefs, unlimited smart groups and more."),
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
    name="留一手：稍后阅读·离线·高亮",
    subtitle="降价提醒、补货通知、书页扫描",
    promo={"ios": "新功能：在干净无广告的阅读器里离线阅读保存的文章，论文公式也排得清清楚楚；边读边高亮。书页扫描后可导出整洁的 PDF 或 Markdown。",
           "mac": "新功能：在可全屏的干净阅读器里离线阅读保存的文章，论文公式也排得清清楚楚；边读边高亮。售罄商品补货时通知你（Pro）。"},
    keywords={"ios": "收藏,书签,剪藏,网页,链接,划线,标注,摘录,读书笔记,论文,文章,PDF,Markdown,扫描书,比价,价格追踪,心愿单,购物清单,机票,行程,截图,阅读器,无广告",
              "mac": "收藏,书签,剪藏,网页,链接,划线,标注,摘录,读书笔记,论文,文章,PDF,Markdown,比价,价格追踪,心愿单,机票,行程,阅读器,无广告,Mac,Safari"},
    intro={"ios": "能离线读、还记得你高亮的稍后阅读 App。\n\n在 Safari 或任意 App 中保存文章、论文和 PDF，在干净无广告的阅读器里随时随地读，飞机上也行。边读边高亮；开通 Pro 后，高亮还会显示在 Safari 的网页上。“留一手”还能把书页变成整洁的 PDF 或 Markdown；开通 Pro 后，保存的商品降价或补货时会通知你。\n\n无需账号，没有服务器。你保存的内容只在你的设备和你自己的 iCloud 里。",
           "mac": "能离线读、还记得你高亮的稍后阅读 App。\n\n在 Safari 或任意 App 中保存文章、论文和 PDF，在干净无广告的阅读器里随时随地读，可在独立窗口中打开或全屏。边读边高亮；开通 Pro 后，高亮还会显示在 Safari 的网页上。开通 Pro 后，保存的商品降价或补货时，“留一手”会通知你。\n\n无需账号，没有服务器。你保存的内容只在你的设备和你自己的 iCloud 里。"},
    sections=[
        ("随时随地读，离线也行", [
            ("all", "保存的文章在干净无广告的阅读器中打开，火车上、飞机上都能读；保存的 PDF 也能离线打开"),
            ("all", "为论文而设计：公式、带编号的方程和表格在任何字号下都排得清清楚楚，还能看到剩余阅读时间"),
            ("mac", "阅读器在独立窗口中打开，可调整大小或全屏"),
            ("all", "自选字体、主题和行宽；在“设置”的“离线副本”中查看每份副本占用的空间"),
            ("all", "Pro：网页更新时副本随之更新，并通过 iCloud 保存在你的所有设备上"),
        ]),
        ("一次高亮，随时找回", [
            ("all", "在阅读器里边读边高亮，轻点高亮即可跳回原处"),
            ("all", "高亮摘录：在 Safari 中选中文字即可保存。同一网页的高亮集中在一个项目里，每一处打开都直接回到网页上的位置"),
            ("all", "Pro：每页高亮不限数量，五种颜色，直接在 Safari 网页上标记，再次打开时仍会显示（免费版每页 3 处）"),
        ]),
        ("聪明购物", [
            ("all", "同一件商品从几家店保存，自动并排比较，最便宜的排在最前"),
            ("all", "自动价格追踪替你盯价，降价了就通知你（Pro）"),
            ("all", "补货提醒：售罄的商品重新有货时第一时间通知你（Pro）"),
            ("ios", "“追踪中”小组件在主屏幕和锁定屏幕上显示今日价格（Pro）"),
            ("mac", "“追踪中”小组件在桌面上显示今日价格（Pro）"),
            ("ios", "在实体店扫描价签，记下价格和店铺"),
        ]),
        ("书页变成能用的文字", [
            ("ios", "书页：扫描后文字保留并可搜索，可导出为整洁的 PDF 或 Markdown（Pro 可一次扫描多页）"),
        ]),
        ("随处保存", [
            ("ios", "在 Safari 或任意 App 中分享；也可以复制链接，在“稍后”中轻点“粘贴”"),
            ("mac", "在 Safari 或任意 App 中分享，使用 Safari 中的“留一手”按钮、⌥⌘S 快速保存，或任意 App 的“服务”菜单"),
            ("mac", "访达、预览或 Safari 中的 PDF：随手保存，一点即可重新打开"),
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
        ("自动整理", [
            ("all", "每条保存都记得你的用意：阅读、购买、尝试、前往、决定、参考或给某人"),
            ("all", "智能分组归拢相关内容，简报为每组总结要点和下一步（Pro）"),
            ("all", "按关键词或按意思搜索：标题、笔记、高亮，以及照片和截图里的文字"),
            ("ios", "截屏整理：把“照片”中的截屏分门别类：收据、票据、商品和笔记"),
        ]),
        ("隐私至上", "“留一手”没有自己的服务器，也无需注册账号。你保存的内容只留在你的设备上，并仅通过你自己的 iCloud 同步。识别、整理和搜索都在设备上完成（支持时使用 Apple 智能）。我们不收集任何数据。本 App 不提供互联网信息服务，无需 ICP 备案。"),
        ("留一手 Pro", "免费版始终可以无限保存、搜索、同步、离线阅读，并使用每周回顾。Pro 增加自动价格追踪、补货提醒、“追踪中”小组件、价格比较、文章副本自动更新并保存在 iCloud、高亮集中保存并在网页上彩色显示、适时提醒、简报、无限智能分组等功能。"),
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
    name="留一手：稍後閱讀·離線·重點標記",
    subtitle="降價提醒、補貨通知、書頁掃描",
    promo={"ios": "新功能：在乾淨無廣告的閱讀器裡離線閱讀儲存的文章，論文公式也排得清清楚楚；邊讀邊標記重點。書頁掃描後可匯出整潔的 PDF 或 Markdown。",
           "mac": "新功能：在可全螢幕的乾淨閱讀器裡離線閱讀儲存的文章，論文公式也排得清清楚楚；邊讀邊標記重點。售完商品補貨時通知你（Pro）。"},
    keywords={"ios": "收藏,書籤,剪報,網頁,連結,螢光筆,畫重點,劃線,摘錄,讀書筆記,論文,文章,PDF,Markdown,掃描書,比價,價格追蹤,願望清單,機票,行程,截圖,閱讀器,無廣告",
              "mac": "收藏,書籤,剪報,網頁,連結,螢光筆,畫重點,劃線,摘錄,讀書筆記,論文,文章,PDF,Markdown,比價,價格追蹤,願望清單,機票,行程,閱讀器,無廣告,Mac,Safari"},
    intro={"ios": "能離線讀、還記得你標記重點的稍後閱讀 App。\n\n在 Safari 或任意 App 中儲存文章、論文和 PDF，在乾淨無廣告的閱讀器裡隨時隨地讀，飛機上也行。邊讀邊標記重點；升級 Pro 後，重點標記也會顯示在 Safari 的網頁上。「留一手」還能把書頁變成整潔的 PDF 或 Markdown；升級 Pro 後，儲存的商品降價或補貨時會通知你。\n\n不需要帳號，沒有伺服器。你儲存的內容只在你的裝置和你自己的 iCloud 裡。",
           "mac": "能離線讀、還記得你標記重點的稍後閱讀 App。\n\n在 Safari 或任意 App 中儲存文章、論文和 PDF，在乾淨無廣告的閱讀器裡隨時隨地讀，可在獨立視窗中開啟或全螢幕。邊讀邊標記重點；升級 Pro 後，重點標記也會顯示在 Safari 的網頁上。升級 Pro 後，儲存的商品降價或補貨時，「留一手」會通知你。\n\n不需要帳號，沒有伺服器。你儲存的內容只在你的裝置和你自己的 iCloud 裡。"},
    sections=[
        ("隨時隨地讀，離線也行", [
            ("all", "儲存的文章在乾淨無廣告的閱讀器中開啟，搭高鐵、搭飛機都能讀；儲存的 PDF 也能離線開啟"),
            ("all", "為論文而設計：公式、帶編號的方程式和表格在任何字級下都排得清清楚楚，還能看到剩餘閱讀時間"),
            ("mac", "閱讀器在獨立視窗中開啟，可調整大小或全螢幕"),
            ("all", "自選字體、主題和行寬；在「設定」的「離線副本」中查看每份副本佔用的空間"),
            ("all", "Pro：網頁更新時副本隨之更新，並透過 iCloud 儲存在你的所有裝置上"),
        ]),
        ("標記一次，隨時找回", [
            ("all", "在閱讀器裡邊讀邊標記重點，輕點重點即可跳回原處"),
            ("all", "重點摘錄：在 Safari 中選中文字即可儲存。同一網頁的重點標記集中在一個項目裡，每一處開啟都直接回到網頁上的位置"),
            ("all", "Pro：每頁重點標記不限數量，五種顏色，直接在 Safari 網頁上標記，再次開啟時仍會顯示（免費版每頁 3 處）"),
        ]),
        ("聰明購物", [
            ("all", "同一件商品從幾家店儲存，自動並排比較，最便宜的排在最前"),
            ("all", "自動價格追蹤替你盯價，降價了就通知你（Pro）"),
            ("all", "補貨提醒：售完的商品重新有貨時第一時間通知你（Pro）"),
            ("ios", "「追蹤中」小工具在主畫面和鎖定畫面上顯示今日價格（Pro）"),
            ("mac", "「追蹤中」小工具在桌面上顯示今日價格（Pro）"),
            ("ios", "在實體店掃描價籤，記下價格和商店"),
        ]),
        ("書頁變成能用的文字", [
            ("ios", "書頁：掃描後文字保留並可搜尋，可輸出為整潔的 PDF 或 Markdown（Pro 可一次掃描多頁）"),
        ]),
        ("隨處儲存", [
            ("ios", "在 Safari 或任意 App 中分享；也可以複製連結，在「稍後」中輕點「貼上」"),
            ("mac", "在 Safari 或任意 App 中分享，使用 Safari 中的「留一手」按鈕、⌥⌘S 快速儲存，或任意 App 的「服務」選單"),
            ("mac", "Finder、預覽或 Safari 中的 PDF：隨手儲存，一點即可重新開啟"),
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
        ("自動整理", [
            ("all", "每條儲存都記得你的用意：閱讀、購買、嘗試、前往、決定、參考或給某人"),
            ("all", "智慧分組歸攏相關內容，簡報為每組總結要點和下一步（Pro）"),
            ("all", "按關鍵詞或按意思搜尋：標題、筆記、重點標記，以及照片和截圖裡的文字"),
            ("ios", "截圖整理：把「照片」中的截圖分門別類：收據、票據、商品和筆記"),
        ]),
        ("隱私至上", "「留一手」沒有自己的伺服器，也無需註冊帳號。你儲存的內容只留在你的裝置上，並僅透過你自己的 iCloud 同步。識別、整理和搜尋都在裝置上完成（支援時使用 Apple Intelligence）。我們不收集任何資料。"),
        ("留一手 Pro", "免費版始終可以無限儲存、搜尋、同步、離線閱讀，並使用每週回顧。Pro 增加自動價格追蹤、補貨提醒、「追蹤中」小工具、價格比較、文章副本自動更新並儲存在 iCloud、重點標記集中儲存並在網頁上彩色顯示、適時提醒、簡報、無限智慧分組等功能。"),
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
    name="あとで使う：あとで読む・オフライン",
    subtitle="ハイライト・値下がり・再入荷通知",
    promo={"ios": "新機能：保存した記事を、広告のないすっきりしたリーダーでオフラインでも。論文の数式もきれいに表示。読みながらハイライト。本のページは PDF や Markdown に。",
           "mac": "新機能：保存した記事を、全画面にもできるすっきりしたリーダーでオフラインでも。論文の数式もきれいに表示。読みながらハイライト。再入荷もお知らせ（Pro）。"},
    keywords={"ios": "ブックマーク,保存,リンク,記事,論文,PDF,マーカー,クリップ,リーダー,広告なし,価格,比較,セール,ほしいもの,買い物,スキャン,本,Markdown,航空券,旅程,スクショ,メモ",
              "mac": "ブックマーク,保存,リンク,記事,論文,PDF,マーカー,クリップ,リーダー,広告なし,価格,比較,セール,ほしいもの,買い物,Markdown,航空券,旅程,Safari,Mac,メモ"},
    intro={"ios": "オフラインで読めて、ハイライトも残る“あとで読む”アプリ。\n\nSafari やほかのアプリから記事・論文・PDF を保存して、広告のないすっきりしたリーダーで、機内でもどこでも。読みながらハイライトでき、Pro ならハイライトが Safari のページにも表示されます。本のページはきれいな PDF や Markdown に。Pro なら、保存した商品の値下がりや再入荷もお知らせします。\n\nアカウント不要、サーバーなし。保存したものは、あなたのデバイスとあなたの iCloud だけに。",
           "mac": "オフラインで読めて、ハイライトも残る“あとで読む”アプリ。\n\nSafari やほかのアプリから記事・論文・PDF を保存して、広告のないすっきりしたリーダーで、専用ウインドウでも全画面でも。読みながらハイライトでき、Pro ならハイライトが Safari のページにも表示されます。Pro なら、保存した商品の値下がりや再入荷もお知らせします。\n\nアカウント不要、サーバーなし。保存したものは、あなたのデバイスとあなたの iCloud だけに。"},
    sections=[
        ("どこでも読める、オフラインでも", [
            ("all", "保存した記事は広告のないすっきりしたリーダーで。電車でも飛行機でも読めて、保存した PDF もオフラインで開けます"),
            ("all", "論文にも：数式、番号付きの式、表をどの文字サイズでもきれいに表示。読み終わるまでの時間もわかります"),
            ("mac", "リーダーは専用のウインドウで開き、サイズ変更やフルスクリーンも自由"),
            ("all", "フォント、テーマ、行の幅を選べます。設定の「オフラインコピー」で各コピーの容量を確認"),
            ("all", "Pro なら：ページが更新されるとコピーも最新に。iCloud ですべてのデバイスに"),
        ]),
        ("一度のハイライトを、いつでも", [
            ("all", "リーダーで読みながらハイライト。タップすればその場所へ戻れます"),
            ("all", "ハイライト：Safari でテキストを選んで保存。同じページのハイライトは1つの項目にまとまり、どれを開いてもページのその位置に戻ります"),
            ("all", "Pro なら：1ページのハイライトは無制限、5色から選べ、Safari のページ上で直接マーク。次に開いた時もページに表示されます（無料版は1ページ3件まで）"),
        ]),
        ("かしこく買い物", [
            ("all", "同じ商品を複数のショップから保存すると、安い順に並べて比較"),
            ("all", "自動価格チェックが値下がりをお知らせ（Pro）"),
            ("all", "再入荷：売り切れ商品がまた買えるようになったらすぐにお知らせ（Pro）"),
            ("ios", "「チェック中」ウィジェットで、今日の価格をホーム画面とロック画面に（Pro）"),
            ("mac", "「チェック中」ウィジェットで、今日の価格をデスクトップに（Pro）"),
            ("ios", "店頭の値札をスキャンして、価格とお店を記録"),
        ]),
        ("本のページを、使えるテキストに", [
            ("ios", "本のページ：スキャンした文字は保存されて検索可能。きれいな PDF や Markdown で書き出せます（複数ページの一括スキャンは Pro）"),
        ]),
        ("どこからでも保存", [
            ("ios", "Safari やどのアプリからでも共有。リンクをコピーして「あとで」で「ペースト」をタップしても保存できます"),
            ("mac", "Safari やどのアプリからでも共有。Safari の「あとで使う」ボタン、⌥⌘S のクイックキャプチャ、各アプリの「サービス」からも"),
            ("mac", "Finder・プレビュー・Safari の PDF も保存。クリックひとつでまた開けます"),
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
        ("自動で整理", [
            ("all", "保存した理由を覚えています：読む・買う・試す・行く・決める・参考・誰かのために"),
            ("all", "スマートグループが関連する保存をまとめ、ブリーフが要点と次の一手を整理（Pro）"),
            ("all", "キーワードでも意味でも検索：タイトル、メモ、ハイライト、写真やスクショ内の文字まで"),
            ("ios", "スクリーンショット整理：写真アプリのスクショを、レシート・チケット・商品・メモに分類"),
        ]),
        ("プライバシー重視", "「あとで使う」には独自のサーバーもアカウントもありません。保存したものはお使いのデバイスに保管され、ご自身の iCloud を通じてのみ同期されます。読み取り・整理・検索はデバイス上で行われます（対応デバイスでは Apple Intelligence を使用）。データは一切収集しません。"),
        ("あとで使う Pro", "無料版でも、保存・検索・同期・オフライン閲覧と週次レビューはずっと無制限。Pro では自動価格チェック、再入荷のお知らせ、「チェック中」ウィジェット、価格比較、保存した記事の自動更新と iCloud 保存、ハイライトのまとめ保存とページ上のカラー表示、モーメント、ブリーフ、無制限のスマートグループなどが使えます。"),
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
    subtitle="Offline, Markieren, Preisalarm",
    promo={"ios": "Neu: Gesicherte Artikel offline in einem klaren, werbefreien Reader lesen, auch Fachartikel mit Formeln. Beim Lesen markieren. Buchseiten als PDF oder Markdown.",
           "mac": "Neu: Gesicherte Artikel offline in einem klaren Reader lesen, auch im Vollbild und mit Formeln. Beim Lesen markieren. Erfahre, wenn Ausverkauftes zurück ist (Pro)."},
    keywords={"ios": "lesezeichen,merkliste,artikel,pdf,markierung,textmarker,reader,vergleich,wunschliste,scan,buch",
              "mac": "lesezeichen,merkliste,artikel,pdf,markierung,textmarker,reader,vergleich,wunschliste,markdown,safari"},
    intro={"ios": "Die Später-lesen-App, die offline funktioniert und deine Markierungen behält.\n\nSichere Artikel, Fachartikel und PDFs aus Safari oder jeder App und lies sie überall in einem klaren, werbefreien Reader, auch im Flugzeug. Dazu: Buchseiten als PDF oder Markdown und, mit Pro, Preis- und Verfügbarkeitsalarme. Kein Konto, keine Server.",
           "mac": "Die Später-lesen-App, die offline funktioniert und deine Markierungen behält.\n\nSichere Artikel, Fachartikel und PDFs aus Safari oder jeder App und lies sie überall in einem klaren, werbefreien Reader, im eigenen Fenster oder im Vollbild. Dazu, mit Pro: Preis- und Verfügbarkeitsalarme. Kein Konto, keine Server."},
    sections=[
        ("ÜBERALL LESEN, AUCH OFFLINE", [
            ("all", "Gesicherte Artikel und PDFs öffnen sich offline in einem klaren Reader ohne Werbung, im Zug wie im Flugzeug"),
            ("all", "Auch für Fachartikel: Formeln, Gleichungen und Tabellen sauber gesetzt, in jeder Textgröße, mit der Restlesezeit"),
            ("mac", "Der Reader öffnet sich in einem eigenen Fenster, in jeder Größe oder im Vollbild"),
            ("all", "Mit Pro: Kopien bleiben aktuell, wenn sich Seiten ändern, und liegen in iCloud auf all deinen Geräten"),
        ]),
        ("EINMAL MARKIERT, IMMER WIEDERGEFUNDEN", [
            ("all", "Im Reader beim Lesen markieren und per Tipp zur Markierung zurückspringen"),
            ("all", "Markierungen: Text in Safari auswählen und sichern. Alle Markierungen einer Seite bleiben in einem Objekt, und jede öffnet sich genau an ihrer Stelle auf der Seite"),
            ("all", "Mit Pro: unbegrenzt Markierungen pro Seite, in fünf Farben, direkt in Safari gesetzt und beim nächsten Besuch wieder angezeigt (Free: 3 pro Seite)"),
        ]),
        ("CLEVERER EINKAUFEN", [
            ("all", "Sichere dasselbe Produkt aus mehreren Shops und sieh sie nebeneinander, das günstigste zuerst"),
            ("all", "Die automatische Preisbeobachtung prüft Preise für dich und meldet, wenn einer fällt (Pro)"),
            ("all", "Wieder verfügbar: erfahre sofort, wenn ein ausverkauftes Produkt wieder zu haben ist (Pro)"),
            ("ios", "Das Widget „Beobachtet“ zeigt die Preise von heute auf dem Home-Bildschirm und dem Sperrbildschirm (Pro)"),
            ("mac", "Das Widget „Beobachtet“ zeigt die Preise von heute auf deinem Schreibtisch (Pro)"),
        ]),
        ("BUCHSEITEN, BEREIT ZUM WEITERNUTZEN", [
            ("ios", "Buchseiten: scannen und ihren Text als PDF oder Markdown exportieren (mehrere Seiten pro Scan mit Pro)"),
        ]),
        ("VON ÜBERALL SICHERN", [
            ("ios", "Teilen aus Safari oder jeder App, oder einen Link kopieren und in „Später“ auf „Einsetzen“ tippen"),
            ("mac", "Teilen aus Safari oder jeder App, mit der Laterwise-Taste in Safari, mit ⌥⌘S für die Schnellerfassung oder über die Dienste jeder App"),
            ("mac", "PDFs aus dem Finder, aus Vorschau oder Safari: gesichert und mit einem Klick wieder geöffnet"),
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
        ("ORGANISIERT SICH SELBST", [
            ("all", "Alles weiß, warum du es gesichert hast: Lesen, Kaufen, Ausprobieren, Hingehen, Entscheiden, Nachschlagen oder Für jemanden"),
            ("all", "Intelligente Gruppen bündeln Zusammengehöriges, Briefings fassen jede Gruppe mit nächsten Schritten zusammen (Pro)"),
            ("all", "Suche nach Wörtern oder nach Bedeutung: Titel, Notizen, Markierungen und Text in Fotos und Screenshots"),
        ]),
        ("PRIVAT VON ANFANG AN", "Laterwise hat keine Server und keine Accounts. Deine Inhalte bleiben auf deinen Geräten und werden nur über dein eigenes iCloud synchronisiert. Erkennen, Ordnen und Suchen passieren auf dem Gerät, mit Apple Intelligence, wo verfügbar. Es werden keine Daten erfasst."),
        ("LATERWISE PRO", "Kostenlos bleiben immer: unbegrenztes Sichern, Suche, Synchronisierung, Offline-Lesen und der Wochenrückblick. Pro bietet Preisbeobachtung, Wieder-verfügbar-Hinweise, das Widget „Beobachtet“, Preisvergleich, aktuelle Artikel in iCloud, farbige Markierungen ohne Limit, Momente, Briefings und mehr."),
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
    subtitle="Hors ligne, surlignage, prix",
    promo={"ios": "Nouveau : lisez vos articles hors ligne dans un lecteur épuré et sans pub, formules comprises. Surlignez en lisant. Scannez des pages de livre en PDF ou Markdown.",
           "mac": "Nouveau : lisez vos articles hors ligne dans un lecteur épuré, en plein écran, formules comprises. Surlignez en lisant. Soyez prévenu du retour en stock (Pro)."},
    keywords={"ios": "favoris,signet,enregistrer,lien,article,pdf,surligner,lecteur,comparateur,envies,scan,livre,markdown",
              "mac": "favoris,signet,enregistrer,lien,article,pdf,surligner,lecteur,comparateur,envies,markdown,safari"},
    intro={"ios": "L’app « à lire plus tard » qui marche hors ligne et garde vos surlignages.\n\nEnregistrez articles, publications et PDF depuis Safari ou n’importe quelle app, et lisez-les partout dans un lecteur épuré et sans pub, même en avion. En plus : des pages de livre en PDF ou Markdown et, avec Pro, des alertes de prix et de retour en stock. Sans compte, sans serveur.",
           "mac": "L’app « à lire plus tard » qui marche hors ligne et garde vos surlignages.\n\nEnregistrez articles, publications et PDF depuis Safari ou n’importe quelle app, et lisez-les partout dans un lecteur épuré et sans pub, dans sa propre fenêtre ou en plein écran. En plus, avec Pro : des alertes de prix et de retour en stock. Sans compte, sans serveur."},
    sections=[
        ("LISEZ PARTOUT, MÊME HORS LIGNE", [
            ("all", "Vos articles et PDF s’ouvrent hors ligne dans un lecteur épuré, sans publicité, dans le train comme en avion"),
            ("all", "Pour les publications aussi : formules, équations et tableaux bien mis en page à toute taille, avec le temps de lecture restant"),
            ("mac", "Le lecteur s’ouvre dans sa propre fenêtre, à redimensionner ou en plein écran"),
            ("all", "Avec Pro : des copies tenues à jour et gardées dans iCloud sur tous vos appareils"),
        ]),
        ("SURLIGNEZ UNE FOIS, RETROUVEZ TOUJOURS", [
            ("all", "Surlignez en lisant dans le lecteur, et touchez un surlignage pour y revenir"),
            ("all", "Surlignages : sélectionnez du texte dans Safari et enregistrez-le. Ceux d’une page restent réunis, et chacun s’ouvre pile à sa place"),
            ("all", "Avec Pro : surlignages illimités par page, en cinq couleurs, posés sur la page dans Safari et affichés à votre retour (3 par page en version gratuite)"),
        ]),
        ("ACHETEZ MALIN", [
            ("all", "Enregistrez un produit dans plusieurs boutiques et comparez-les, le moins cher en premier"),
            ("all", "Le suivi auto des prix les surveille pour vous et vous prévient dès qu’un prix baisse (Pro)"),
            ("all", "Retour en stock : soyez prévenu dès qu’un produit épuisé revient (Pro)"),
            ("ios", "Le widget Suivi affiche les prix du jour sur l’écran d’accueil et l’écran verrouillé (Pro)"),
            ("mac", "Le widget Suivi affiche les prix du jour sur votre bureau (Pro)"),
        ]),
        ("DES PAGES DE LIVRE EXPLOITABLES", [
            ("ios", "Pages de livres : scannez-les, puis exportez leur texte en PDF ou en Markdown (plusieurs pages par scan avec Pro)"),
        ]),
        ("ENREGISTREZ DE PARTOUT", [
            ("ios", "Partagez depuis Safari ou n’importe quelle app, ou copiez un lien et touchez Coller dans Plus tard"),
            ("mac", "Partagez depuis Safari ou n’importe quelle app, avec le bouton Laterwise dans Safari, ⌥⌘S pour la capture rapide ou les Services de chaque app"),
            ("mac", "PDF du Finder, d’Aperçu ou de Safari : gardés et rouverts d’un clic"),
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
        ("S’ORGANISE TOUT SEUL", [
            ("all", "Chaque enregistrement sait pourquoi vous l’avez gardé : Lire, Acheter, Essayer, Y aller, Décider, Référence ou Pour quelqu’un"),
            ("all", "Les groupes intelligents rassemblent ce qui va ensemble, et les synthèses résument chaque groupe avec les prochaines étapes (Pro)"),
            ("all", "Recherchez par mots ou par sens : titres, notes, surlignages et texte des photos et captures d’écran"),
        ]),
        ("CONFIDENTIEL PAR NATURE", "Laterwise n’a ni serveur ni compte. Vos enregistrements restent sur vos appareils et se synchronisent uniquement via votre propre iCloud. L’analyse, le tri et la recherche se font sur l’appareil, avec Apple Intelligence quand elle est disponible. Aucune donnée n’est collectée."),
        ("LATERWISE PRO", "La version gratuite garde toujours l’enregistrement illimité, la recherche, la synchronisation, la lecture hors ligne et la revue hebdomadaire. Pro ajoute le suivi des prix, les alertes de retour en stock, le widget Suivi, la comparaison des prix, des articles à jour dans iCloud, les surlignages illimités en couleur, les Moments, les synthèses et plus encore."),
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
    subtitle="Offline, resaltar y precios",
    promo={"ios": "Novedad: lee tus artículos sin conexión en un lector limpio y sin anuncios, fórmulas incluidas. Resalta mientras lees. Escanea páginas de libros a PDF o Markdown.",
           "mac": "Novedad: lee tus artículos sin conexión en un lector limpio, a pantalla completa, fórmulas incluidas. Resalta mientras lees. Entérate cuando algo vuelve (Pro)."},
    keywords={"ios": "marcadores,guardar,enlace,artículo,pdf,lector,subrayar,comparar,ofertas,escanear,libro,markdown",
              "mac": "marcadores,guardar,enlace,artículo,pdf,lector,subrayar,comparar,ofertas,markdown,safari"},
    intro={"ios": "La app para leer más tarde que funciona sin conexión y conserva tus resaltados.\n\nGuarda artículos, papers y PDF desde Safari o cualquier app, y léelos donde sea en un lector limpio y sin anuncios, incluso en el avión. Además: páginas de libros a PDF o Markdown y, con Pro, alertas de precio y de reposición. Sin cuenta, sin servidores.",
           "mac": "La app para leer más tarde que funciona sin conexión y conserva tus resaltados.\n\nGuarda artículos, papers y PDF desde Safari o cualquier app, y léelos donde sea en un lector limpio y sin anuncios, en su propia ventana o a pantalla completa. Además, con Pro: alertas de precio y de reposición. Sin cuenta, sin servidores."},
    sections=[
        ("LEE DONDE SEA, INCLUSO SIN CONEXIÓN", [
            ("all", "Tus artículos y PDF guardados se abren sin conexión en un lector limpio, sin anuncios, en el tren o en el avión"),
            ("all", "Pensado también para papers: fórmulas, ecuaciones numeradas y tablas bien maquetadas en cualquier tamaño de texto, con el tiempo de lectura restante"),
            ("mac", "El lector se abre en su propia ventana, para cambiar su tamaño o verla a pantalla completa"),
            ("all", "Con Pro: copias al día cuando cambian las páginas, y guardadas en iCloud en todos tus dispositivos"),
        ]),
        ("RESALTA UNA VEZ, ENCUÉNTRALO SIEMPRE", [
            ("all", "Resalta mientras lees en el lector y toca un resaltado para volver a él"),
            ("all", "Resaltados: selecciona texto en Safari y guárdalo. Los resaltados de una página quedan juntos en un solo elemento, y cada uno se abre justo en su lugar de la página"),
            ("all", "Con Pro: resaltados ilimitados por página, en cinco colores, marcados directamente en la página en Safari y visibles de nuevo cuando vuelves (la versión gratuita mantiene 3 por página)"),
        ]),
        ("COMPRA CON CABEZA", [
            ("all", "Guarda el mismo producto de varias tiendas y compáralos lado a lado, el más barato primero"),
            ("all", "El seguimiento automático de precios los revisa por ti y te avisa cuando uno baja (Pro)"),
            ("all", "De nuevo disponible: entérate en cuanto un producto agotado se pueda volver a comprar (Pro)"),
            ("ios", "El widget En seguimiento muestra los precios de hoy en tu pantalla de inicio y de bloqueo (Pro)"),
            ("mac", "El widget En seguimiento muestra los precios de hoy en tu escritorio (Pro)"),
        ]),
        ("PÁGINAS DE LIBROS LISTAS PARA USAR", [
            ("ios", "Páginas de libros: escanéalas y su texto se guarda y se puede buscar; expórtalo como PDF o Markdown limpio (varias páginas por escaneo con Pro)"),
        ]),
        ("GUARDA DESDE CUALQUIER LUGAR", [
            ("ios", "Comparte desde Safari o cualquier app, o copia un enlace y toca Pegar en Más tarde"),
            ("mac", "Comparte desde Safari o cualquier app, con el botón de Laterwise en Safari, ⌥⌘S para la captura rápida o los Servicios de cualquier app"),
            ("mac", "PDF del Finder, Vista Previa o Safari: guardados y abiertos de nuevo con un clic"),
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
        ("SE ORGANIZA SOLO", [
            ("all", "Todo recuerda por qué lo guardaste: Leer, Comprar, Probar, Ir, Decidir, Referencia o Para alguien"),
            ("all", "Los grupos inteligentes reúnen lo relacionado y los Resúmenes condensan cada grupo con los próximos pasos (Pro)"),
            ("all", "Busca por palabras o por significado: títulos, notas, resaltados y el texto de fotos y capturas"),
        ]),
        ("PRIVADO POR DISEÑO", "Laterwise no tiene servidores ni cuentas. Lo que guardas se queda en tus dispositivos y se sincroniza solo a través de tu propio iCloud. El análisis, la organización y la búsqueda se hacen en el dispositivo, con Apple Intelligence cuando está disponible. No se recopila ningún dato."),
        ("LATERWISE PRO", "La versión gratuita mantiene siempre guardado ilimitado, búsqueda, sincronización, lectura sin conexión y la Revisión semanal. Pro añade seguimiento de precios, avisos de nuevo disponible, el widget En seguimiento, comparación de precios, artículos al día en iCloud, resaltados ilimitados en color, Momentos, Resúmenes y más."),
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
    intro = d["intro"]
    parts = [intro[platform] if isinstance(intro, dict) else intro]
    for heading, body in d["sections"]:
        if isinstance(body, str):
            text = body
            if heading == d["sections"][-1][0]:
                text += "\n" + "\n".join("• " + line for line in d["pro"])
            parts.append(f"{heading}\n{text}")
        else:
            lines = [f"• {t}" for p, t in body if p in ("all", platform)]
            if lines:  # A section with nothing on this platform (book pages on the Mac) is left out.
                parts.append(heading + "\n" + "\n".join(lines))
    parts.append(d["footer"])
    return "\n\n".join(parts)


# What's New, for the version being submitted: each line for both platforms ("all") or
# one ("ios": Safari's Share on iPhone and iPad, which the Mac's never lost the link of).
VERSION = "1.1.0"
WHATS_NEW = {
    "en": [
        ("all", "New: read your saved articles offline, on a train or a plane, in a clean Reader. Highlight there, tap a highlight to jump to it, and see your highlights in Safari once you're online."),
        ("all", "The Reader is made for papers too: formulas, numbered equations and tables laid out cleanly at any text size, and the time left to read."),
        ("mac", "The Reader opens in its own window, to resize or make full screen."),
        ("all", "Saved PDFs open offline too, and Settings › Offline Copies shows what each copy takes."),
        ("all", "Pin what matters to the top of Later."),
        ("all", "The Safari extension saves highlights and pages more reliably, and sharing always saves the page you're on."),
        ("ios", "Book scans read more accurately and keep every page searchable. New: export their text as a clean PDF or Markdown, or copy it."),
        ("all", "Search finds Chinese and Japanese words in the middle of a sentence, and papers by author, journal and keyword."),
        ("all", "Saved papers show their authors, journal, abstract and keywords from more publishers. Tap a keyword to find everything else saved on it."),
        ("ios", "A redesigned Screenshots search."),
        ("all", "Price comparison reads better: each shop on its own row, with how much more it costs."),
        ("all", "Variants chosen in shopping apps are saved with their own price, a product's style, size or shade is shown with it, and more shops show their pictures."),
        ("all", "Next Actions shows each item and its time at a glance."),
        ("all", "Quiet hours and the Weekly Review can start at any minute."),
        ("all", "New in Pro: saved articles kept up to date, and kept in iCloud on all your devices."),
        ("all", "New in Pro: know when a sold-out product is back in stock."),
        ("ios", "New in Pro: a Watching widget for your Home Screen and Lock Screen, with today's prices."),
        ("mac", "New in Pro: a Watching widget for your desktop, with today's prices."),
    ],
    "zh-Hans": [
        ("all", "新功能：在干净的阅读器里离线阅读保存的文章，火车上、飞机上都能读。可以在阅读器里高亮，轻点高亮直接跳到原处，联网后高亮也会显示在 Safari 中。"),
        ("all", "阅读器也为论文而设计：公式、带编号的方程和表格在任何字号下都排得清清楚楚，还能看到剩余阅读时间。"),
        ("mac", "阅读器在独立窗口中打开，可调整大小或全屏。"),
        ("all", "保存的 PDF 也能离线打开；在“设置”›“离线副本”中查看每份副本占用的空间。"),
        ("all", "把重要的内容置顶在“稍后”最上方。"),
        ("all", "Safari 扩展保存高亮和网页更可靠，分享时总是保存你正在看的网页。"),
        ("ios", "书页扫描识别更准确，每一页都保留并可搜索。新功能：将文字导出为整洁的 PDF 或 Markdown，或直接拷贝。"),
        ("all", "搜索能找到句子中间的中文和日文词语，也能按作者、期刊和关键词找到论文。"),
        ("all", "保存的论文显示作者、期刊、摘要和关键词，支持更多出版平台。轻点关键词，即可找到所有相关的保存。"),
        ("ios", "全新设计的截屏搜索。"),
        ("all", "价格比较更清楚：每家店一行，并显示贵了多少。"),
        ("all", "在购物 App 中选择的款式会以自己的价格保存，并显示商品的款式、尺码或色号；更多店铺可显示商品图片。"),
        ("all", "“下一步行动”一眼就能看到每一项和它的时间。"),
        ("all", "勿扰时段和每周回顾可以精确到分钟。"),
        ("all", "Pro 新增：保存的文章自动保持最新，并通过 iCloud 保存在你的所有设备上。"),
        ("all", "Pro 新增：售罄的商品补货时通知你。"),
        ("ios", "Pro 新增：“追踪中”小组件，在主屏幕和锁定屏幕上显示今日价格。"),
        ("mac", "Pro 新增：“追踪中”小组件，在桌面上显示今日价格。"),
    ],
    "zh-Hant": [
        ("all", "新功能：在乾淨的閱讀器裡離線閱讀儲存的文章，搭高鐵、搭飛機都能讀。可以在閱讀器裡畫重點，輕點重點標記直接跳到原處，連網後也會顯示在 Safari 中。"),
        ("all", "閱讀器也為論文而設計：公式、帶編號的方程式和表格在任何字級下都排得清清楚楚，還能看到剩餘閱讀時間。"),
        ("mac", "閱讀器在獨立視窗中開啟，可調整大小或全螢幕。"),
        ("all", "儲存的 PDF 也能離線開啟；在「設定」›「離線副本」中查看每份副本佔用的空間。"),
        ("all", "把重要的內容置頂在「稍後」最上方。"),
        ("all", "Safari 延伸功能儲存重點標記和網頁更可靠，分享時總是儲存你正在看的網頁。"),
        ("ios", "書頁掃描辨識更準確，每一頁都保留並可搜尋。新功能：將文字輸出為整潔的 PDF 或 Markdown，或直接拷貝。"),
        ("all", "搜尋能找到句子中間的中文和日文詞語，也能依作者、期刊和關鍵詞找到論文。"),
        ("all", "儲存的論文顯示作者、期刊、摘要和關鍵詞，支援更多出版平台。輕點關鍵詞，即可找到所有相關的儲存。"),
        ("ios", "全新設計的截圖搜尋。"),
        ("all", "價格比較更清楚：每家店一行，並顯示貴了多少。"),
        ("all", "在購物 App 中選擇的款式會以自己的價格儲存，並顯示商品的款式、尺寸或色號；更多商店可顯示商品圖片。"),
        ("all", "「下一步行動」一眼就能看到每一項和它的時間。"),
        ("all", "勿擾時段和每週回顧可以精確到分鐘。"),
        ("all", "Pro 新增：儲存的文章自動保持最新，並透過 iCloud 儲存在你的所有裝置上。"),
        ("all", "Pro 新增：售完的商品補貨時通知你。"),
        ("ios", "Pro 新增：「追蹤中」小工具，在主畫面和鎖定畫面上顯示今日價格。"),
        ("mac", "Pro 新增：「追蹤中」小工具，在桌面上顯示今日價格。"),
    ],
    "ja": [
        ("all", "新機能：保存した記事を、すっきりしたリーダーでオフラインでも。電車でも飛行機でも読めます。リーダーでハイライトし、タップでその場所へ。オンラインになると Safari にも表示されます。"),
        ("all", "リーダーは論文にも：数式、番号付きの式、表をどの文字サイズでもきれいに表示。読み終わるまでの時間もわかります。"),
        ("mac", "リーダーは専用のウインドウで開き、サイズ変更やフルスクリーンも自由です。"),
        ("all", "保存した PDF もオフラインで開けます。設定 ›「オフラインコピー」で各コピーの容量を確認できます。"),
        ("all", "大事なものを「あとで」の一番上にピンで固定。"),
        ("all", "Safari 機能拡張でのハイライトとページの保存がより確実に。共有すると、いま見ているページを必ず保存します。"),
        ("ios", "本のスキャンがより正確に。すべてのページを保存して検索できます。新機能：テキストをきれいな PDF や Markdown で書き出し、コピーも。"),
        ("all", "文の途中にある中国語や日本語の言葉も検索で見つかるように。論文は著者、ジャーナル、キーワードでも検索できます。"),
        ("all", "保存した論文に著者、ジャーナル、概要、キーワードを表示。対応する出版社が増えました。キーワードをタップすると、関連する保存がすべて見つかります。"),
        ("ios", "スクリーンショット検索を一新。"),
        ("all", "価格比較が見やすく：ショップごとに1行で、いくら高いかも表示。"),
        ("all", "ショッピングアプリで選んだバリエーションは、それぞれの価格で保存。スタイル、サイズ、色も表示し、写真を表示できるショップも増えました。"),
        ("all", "「次のアクション」で、各項目とその時間がひと目でわかります。"),
        ("all", "おやすみ時間と週次レビューを分単位で設定できます。"),
        ("all", "Pro に追加：保存した記事を自動で最新に保ち、iCloud ですべてのデバイスに。"),
        ("all", "Pro に追加：売り切れ商品の再入荷をお知らせ。"),
        ("ios", "Pro に追加：今日の価格をホーム画面とロック画面に表示する「チェック中」ウィジェット。"),
        ("mac", "Pro に追加：今日の価格をデスクトップに表示する「チェック中」ウィジェット。"),
    ],
    "de": [
        ("all", "Neu: Lies gesicherte Artikel offline, im Zug oder im Flugzeug, in einem klaren Reader. Markiere dort, tippe auf eine Markierung, um zu ihr zu springen, und sieh deine Markierungen in Safari, sobald du online bist."),
        ("all", "Der Reader ist auch für Fachartikel gemacht: Formeln, nummerierte Gleichungen und Tabellen sauber gesetzt, in jeder Textgröße, mit der verbleibenden Lesezeit."),
        ("mac", "Der Reader öffnet sich in einem eigenen Fenster, in jeder Größe oder im Vollbild."),
        ("all", "Gesicherte PDFs öffnen sich auch offline, und Einstellungen › Offline-Kopien zeigt, wie viel Platz jede Kopie belegt."),
        ("all", "Hefte Wichtiges oben in „Später“ an."),
        ("all", "Die Safari-Erweiterung sichert Markierungen und Seiten zuverlässiger, und Teilen sichert immer die Seite, auf der du bist."),
        ("ios", "Buchscans werden genauer erkannt, und jede Seite bleibt durchsuchbar. Neu: Exportiere ihren Text als sauberes PDF oder Markdown, oder kopiere ihn."),
        ("all", "Die Suche findet chinesische und japanische Wörter mitten im Satz und Fachartikel nach Autor, Zeitschrift und Schlagwort."),
        ("all", "Gesicherte Fachartikel zeigen Autoren, Zeitschrift, Zusammenfassung und Schlagwörter, von mehr Verlagen. Tippe auf ein Schlagwort, um alles andere dazu zu finden."),
        ("ios", "Eine neu gestaltete Suche in Bildschirmfotos."),
        ("all", "Der Preisvergleich liest sich besser: jeder Shop in einer eigenen Zeile, mit dem Mehrpreis."),
        ("all", "In Shopping-Apps gewählte Varianten werden mit ihrem eigenen Preis gesichert, Stil, Größe oder Farbton eines Produkts erscheinen dazu, und mehr Shops zeigen ihre Bilder."),
        ("all", "„Nächste Schritte“ zeigt jedes Objekt und seine Zeit auf einen Blick."),
        ("all", "Ruhezeiten und der Wochenrückblick können zu jeder Minute beginnen."),
        ("all", "Neu in Pro: Gesicherte Artikel bleiben aktuell und liegen in iCloud auf all deinen Geräten."),
        ("all", "Neu in Pro: Erfahre, wenn ein ausverkauftes Produkt wieder verfügbar ist."),
        ("ios", "Neu in Pro: das Widget „Beobachtet“ für Home- und Sperrbildschirm, mit den Preisen von heute."),
        ("mac", "Neu in Pro: das Widget „Beobachtet“ für deinen Schreibtisch, mit den Preisen von heute."),
    ],
    "fr": [
        ("all", "Nouveau : lisez vos articles enregistrés hors ligne, dans le train ou en avion, dans un lecteur épuré. Surlignez-y, touchez un surlignage pour y aller, et retrouvez vos surlignages dans Safari une fois en ligne."),
        ("all", "Le lecteur est pensé aussi pour les publications : formules, équations numérotées et tableaux bien mis en page à toute taille de texte, avec le temps de lecture restant."),
        ("mac", "Le lecteur s’ouvre dans sa propre fenêtre, à redimensionner ou en plein écran."),
        ("all", "Vos PDF enregistrés s’ouvrent aussi hors ligne, et Réglages › Copies hors ligne montre la place de chaque copie."),
        ("all", "Épinglez l’essentiel en haut de Plus tard."),
        ("all", "L’extension Safari enregistre surlignages et pages de façon plus fiable, et le partage enregistre toujours la page où vous êtes."),
        ("ios", "Les scans de livres sont mieux reconnus et chaque page reste consultable. Nouveau : exportez leur texte en PDF ou en Markdown propre, ou copiez-le."),
        ("all", "La recherche trouve les mots chinois et japonais au milieu d’une phrase, et les publications par auteur, revue et mot-clé."),
        ("all", "Les publications enregistrées affichent auteurs, revue, résumé et mots-clés, chez davantage d’éditeurs. Touchez un mot-clé pour retrouver tout ce qui s’y rapporte."),
        ("ios", "Une recherche dans les captures d’écran repensée."),
        ("all", "La comparaison des prix se lit mieux : chaque boutique sur sa ligne, avec l’écart de prix."),
        ("all", "Les variantes choisies dans les apps de shopping sont enregistrées avec leur propre prix, le style, la taille ou la teinte d’un produit s’affiche avec lui, et plus de boutiques montrent leurs photos."),
        ("all", "Prochaines actions montre chaque élément et son heure d’un coup d’œil."),
        ("all", "Les heures calmes et la revue hebdomadaire peuvent commencer à la minute près."),
        ("all", "Nouveau dans Pro : des articles enregistrés tenus à jour et gardés dans iCloud sur tous vos appareils."),
        ("all", "Nouveau dans Pro : soyez prévenu quand un produit épuisé est de retour en stock."),
        ("ios", "Nouveau dans Pro : le widget Suivi pour l’écran d’accueil et l’écran verrouillé, avec les prix du jour."),
        ("mac", "Nouveau dans Pro : le widget Suivi pour votre bureau, avec les prix du jour."),
    ],
    "es": [
        ("all", "Novedad: lee tus artículos guardados sin conexión, en el tren o en el avión, en un lector limpio. Resalta ahí, toca un resaltado para ir a él y ve tus resaltados en Safari cuando vuelvas a estar en línea."),
        ("all", "El lector está pensado también para papers: fórmulas, ecuaciones numeradas y tablas bien maquetadas en cualquier tamaño de texto, con el tiempo de lectura restante."),
        ("mac", "El lector se abre en su propia ventana, para cambiar su tamaño o verla a pantalla completa."),
        ("all", "Tus PDF guardados también se abren sin conexión, y Ajustes › Copias sin conexión muestra cuánto ocupa cada copia."),
        ("all", "Fija lo importante arriba en Más tarde."),
        ("all", "La extensión de Safari guarda resaltados y páginas de forma más fiable, y compartir siempre guarda la página en la que estás."),
        ("ios", "Los escaneos de libros se reconocen mejor y cada página se puede buscar. Novedad: exporta su texto como PDF o Markdown limpio, o cópialo."),
        ("all", "La búsqueda encuentra palabras en chino y japonés en mitad de una frase, y papers por autor, revista y palabra clave."),
        ("all", "Los papers guardados muestran autores, revista, resumen y palabras clave, de más editoriales. Toca una palabra clave para encontrar todo lo demás guardado sobre ella."),
        ("ios", "Una búsqueda de capturas de pantalla rediseñada."),
        ("all", "La comparación de precios se lee mejor: cada tienda en su fila, con cuánto más cuesta."),
        ("all", "Las variantes elegidas en apps de compras se guardan con su propio precio, se muestra el estilo, la talla o el tono de un producto, y más tiendas muestran sus fotos."),
        ("all", "Próximas acciones muestra cada elemento y su hora de un vistazo."),
        ("all", "Las horas de silencio y la Revisión semanal pueden empezar en cualquier minuto."),
        ("all", "Nuevo en Pro: artículos guardados siempre al día y guardados en iCloud en todos tus dispositivos."),
        ("all", "Nuevo en Pro: entérate cuando un producto agotado vuelve a estar disponible."),
        ("ios", "Nuevo en Pro: el widget En seguimiento para tu pantalla de inicio y de bloqueo, con los precios de hoy."),
        ("mac", "Nuevo en Pro: el widget En seguimiento para tu escritorio, con los precios de hoy."),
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
