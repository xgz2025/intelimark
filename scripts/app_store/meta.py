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
    promo={"ios": "Lost a link? Find any saved article by a word inside it. Read offline, ad-free, and highlight. Get alerts when a price drops or it's back in stock (Pro). No account.",
           "mac": "Lost a link? Find any saved article by a word inside it. Read offline, ad-free, and highlight. Get alerts when a price drops or it's back in stock (Pro). No account."},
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
            ("all", "Save the same product from several shops and see them side by side, cheapest first (Pro)"),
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
            ("all", "Search by words or by meaning: every word of saved articles, your notes and highlights, and the text in photos and screenshots"),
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
    promo={"ios": "忘了存在哪儿？用文章里的任意一个词就能找回。离线、无广告阅读，边读边高亮；降价或补货时提醒你（Pro）。无需账号。",
           "mac": "忘了存在哪儿？用文章里的任意一个词就能找回。离线、无广告阅读，边读边高亮；降价或补货时提醒你（Pro）。无需账号。"},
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
            ("all", "同一件商品从几家店保存，自动并排比较，最便宜的排在最前（Pro）"),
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
            ("all", "按关键词或按意思搜索：已存文章的全文、笔记、高亮，以及照片和截图里的文字"),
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
    promo={"ios": "忘了存在哪裡？用文章裡的任何一個詞就能找回。離線、無廣告閱讀，邊讀邊標記重點；降價或補貨時通知你（Pro）。無需帳號。",
           "mac": "忘了存在哪裡？用文章裡的任何一個詞就能找回。離線、無廣告閱讀，邊讀邊標記重點；降價或補貨時通知你（Pro）。無需帳號。"},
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
            ("all", "同一件商品從幾家店儲存，自動並排比較，最便宜的排在最前（Pro）"),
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
            ("all", "按關鍵詞或按意思搜尋：已儲存文章的全文、筆記、重點標記，以及照片和截圖裡的文字"),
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
    promo={"ios": "どこに保存したか忘れても、本文のひと言で見つかります。広告なしでオフラインでも読めて、ハイライトも。値下がり・再入荷もお知らせ（Pro）。アカウント不要。",
           "mac": "どこに保存したか忘れても、本文のひと言で見つかります。広告なしでオフラインでも読めて、ハイライトも。値下がり・再入荷もお知らせ（Pro）。アカウント不要。"},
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
            ("all", "同じ商品を複数のショップから保存すると、安い順に並べて比較（Pro）"),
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
            ("all", "キーワードでも意味でも検索：保存した記事の本文全体、メモ、ハイライト、写真やスクショ内の文字まで"),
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
    promo={"ios": "Link vergessen? Finde jeden gesicherten Artikel über ein Wort darin. Offline und werbefrei lesen und markieren. Alarm bei Preissenkung oder Wiederverfügbarkeit (Pro).",
           "mac": "Link vergessen? Finde jeden gesicherten Artikel über ein Wort darin. Offline und werbefrei lesen und markieren. Alarm bei Preissenkung oder Wiederverfügbarkeit (Pro)."},
    keywords={"ios": "lesezeichen,artikel,pdf,textmarker,reader,vergleich,wunschliste,scan,buch,preisverlauf,angebot",
              "mac": "lesezeichen,artikel,pdf,textmarker,reader,vergleich,wunschliste,markdown,safari,preisverlauf,angebot"},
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
            ("all", "Sichere dasselbe Produkt aus mehreren Shops und sieh sie nebeneinander, das günstigste zuerst (Pro)"),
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
            ("all", "Suche nach Wörtern oder Bedeutung: der ganze Text gespeicherter Artikel, Notizen, Markierungen und Text in Fotos"),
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
    promo={"ios": "Lien oublié ? Retrouvez un article par un mot qu'il contient. Lisez hors ligne, sans pub, et surlignez. Alerte si le prix baisse ou s'il revient (Pro). Sans compte.",
           "mac": "Lien oublié ? Retrouvez un article par un mot qu'il contient. Lisez hors ligne, sans pub, et surlignez. Alerte si le prix baisse ou s'il revient (Pro). Sans compte."},
    keywords={"ios": "favoris,article,pdf,surligner,lecteur,comparateur,envies,scan,livre,suivi,alerte,stock,promo",
              "mac": "favoris,article,pdf,surligner,lecteur,comparateur,envies,markdown,safari,suivi,alerte,stock,promo"},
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
            ("all", "Enregistrez un produit dans plusieurs boutiques et comparez-les, le moins cher en premier (Pro)"),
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
            ("all", "Recherchez par mots ou par sens : tout le texte des articles, notes, surlignages, texte des photos"),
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
    promo={"ios": "¿Perdiste el enlace? Encuentra un artículo por una palabra de su texto. Lee sin conexión y sin anuncios, y resalta. Avisos de bajada de precio o reposición (Pro).",
           "mac": "¿Perdiste el enlace? Encuentra un artículo por una palabra de su texto. Lee sin conexión y sin anuncios, y resalta. Avisos de bajada de precio o reposición (Pro)."},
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
            ("all", "Guarda el mismo producto de varias tiendas y compáralos lado a lado, el más barato primero (Pro)"),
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
            ("all", "Busca por palabras o significado: todo el texto de los artículos, notas, resaltados y texto de fotos"),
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
VERSION = "1.1.1"
WHATS_NEW = {
    "en": [
        ("all", "Search now looks through the whole of each saved article, not only its first paragraphs. Articles you saved earlier are included."),
        ("all", "Numbered lists in papers now show each number once in the Reader, instead of twice."),
        ("all", "Already saved one? Choose Refresh Copy on it to update its offline copy."),
    ],
    "zh-Hans": [
        ("all", "搜索现在会查找已存文章的全文，而不只是开头几段；之前存过的文章也包括在内。"),
        ("all", "论文中的编号列表在阅读器里不再重复显示编号。"),
        ("all", "已经存过的文章，选择“刷新副本”即可更新离线副本。"),
    ],
    "zh-Hant": [
        ("all", "搜尋現在會查找已儲存文章的全文，而不只是開頭幾段；先前儲存的文章也包括在內。"),
        ("all", "論文中的編號清單在閱讀器裡不再重複顯示編號。"),
        ("all", "已經儲存過的文章，選擇「重新整理副本」即可更新離線副本。"),
    ],
    "ja": [
        ("all", "検索が、保存した記事の冒頭だけでなく本文全体を対象にするようになりました。以前に保存した記事も対象です。"),
        ("all", "論文の番号付きリストで、リーダーに番号が二重に表示される問題を修正しました。"),
        ("all", "保存済みの記事は「コピーを更新」でオフライン用コピーを更新できます。"),
    ],
    "de": [
        ("all", "Die Suche durchsucht jetzt den ganzen Text gespeicherter Artikel, nicht nur die ersten Absätze – auch früher gespeicherte."),
        ("all", "Nummerierte Listen in Fachartikeln zeigen jede Nummer im Reader jetzt nur noch einmal."),
        ("all", "Schon gespeichert? Wähle „Kopie aktualisieren“, um die Offline-Kopie zu erneuern."),
    ],
    "fr": [
        ("all", "La recherche parcourt désormais tout le texte des articles enregistrés, pas seulement les premiers paragraphes, y compris ceux enregistrés avant."),
        ("all", "Dans les articles scientifiques, les listes numérotées n'affichent plus chaque numéro deux fois dans le Lecteur."),
        ("all", "Déjà enregistré ? Choisissez « Actualiser la copie » pour mettre à jour la copie hors ligne."),
    ],
    "es": [
        ("all", "La búsqueda ahora recorre todo el texto de los artículos guardados, no solo los primeros párrafos, también los que guardaste antes."),
        ("all", "Las listas numeradas de los artículos científicos ya no muestran cada número dos veces en el Lector."),
        ("all", "¿Ya lo guardaste? Elige «Actualizar copia» para renovar la copia sin conexión."),
    ],
}

# What's New for 1.1.0, kept for reference.
WHATS_NEW_1_1_0 = {
    "en": [
        ("all", "Read offline: saved articles and PDFs open in a clean, ad-free Reader, even on a plane."),
        ("all", "Highlight as you read in the Reader, and tap a highlight to jump back to it. With Pro, your highlights also show on the page in Safari."),
        ("all", "Made for papers: formulas, numbered equations, figures and tables at any text size, with the time left to read."),
        ("mac", "The Reader opens in its own window: resize it or go full screen."),
        ("ios", "Book scans: export the text as a clean PDF or Markdown, or copy it."),
        ("all", "Back in stock (Pro): know as soon as a sold-out product can be bought again."),
        ("ios", "Watching widget (Pro): today's prices on your Home Screen and Lock Screen."),
        ("mac", "Watching widget (Pro): today's prices on your desktop."),
        ("all", "Pro also keeps your offline copies up to date, and in iCloud on all your devices."),
        ("all", "Also new: pin items to the top of Later, see how much space offline copies take, and find papers by author, journal or keyword."),
        ("ios", "Also improved: a clearer price comparison, variants chosen in shopping apps saved with their own price, a redesigned Screenshots search, better Chinese and Japanese search, and a more reliable Safari extension."),
        ("mac", "Also improved: a clearer price comparison, variants chosen in shopping apps saved with their own price, better Chinese and Japanese search, and a more reliable Safari extension."),
    ],
    "zh-Hans": [
        ("all", "离线阅读：保存的文章和 PDF 在干净、无广告的阅读器中打开，飞机上也能读。"),
        ("all", "边读边高亮，轻点高亮即可跳回原处。开通 Pro 后，高亮还会显示在 Safari 的网页上。"),
        ("all", "为论文而设计：公式、带编号的方程、图和表格在任何字号下都清晰排版，还能看到剩余阅读时间。"),
        ("mac", "阅读器在独立窗口中打开，可调整大小或全屏。"),
        ("ios", "书页扫描：将文字导出为整洁的 PDF 或 Markdown，或直接拷贝。"),
        ("all", "补货提醒（Pro）：售罄的商品一旦可以购买，立即通知你。"),
        ("ios", "“追踪中”小组件（Pro）：在主屏幕和锁定屏幕上查看今天的价格。"),
        ("mac", "“追踪中”小组件（Pro）：在桌面上查看今天的价格。"),
        ("all", "Pro 还会让离线副本保持最新，并通过 iCloud 同步到你的所有设备。"),
        ("all", "另外新增：把项目置顶在“稍后”最上方，查看离线副本占用的空间，按作者、期刊或关键词查找论文。"),
        ("ios", "其他改进：价格比较更清楚，在购物 App 中选的款式以自己的价格保存，截屏搜索全新设计，中文和日文搜索更准确，Safari 扩展更可靠。"),
        ("mac", "其他改进：价格比较更清楚，在购物 App 中选的款式以自己的价格保存，中文和日文搜索更准确，Safari 扩展更可靠。"),
    ],
    "zh-Hant": [
        ("all", "離線閱讀：儲存的文章和 PDF 在乾淨、無廣告的閱讀器中開啟，搭飛機也能讀。"),
        ("all", "邊讀邊做重點標記，點一下標記即可跳回原處。開通 Pro 後，重點標記也會顯示在 Safari 的網頁上。"),
        ("all", "為論文而設計：公式、編號方程式、圖和表格在任何字級下都清楚排版，還能看到剩餘閱讀時間。"),
        ("mac", "閱讀器在獨立視窗中開啟，可調整大小或全螢幕。"),
        ("ios", "書頁掃描：將文字輸出為整潔的 PDF 或 Markdown，或直接拷貝。"),
        ("all", "補貨通知（Pro）：售完的商品一可以購買，立即通知你。"),
        ("ios", "「追蹤中」小工具（Pro）：在主畫面和鎖定畫面上查看今天的價格。"),
        ("mac", "「追蹤中」小工具（Pro）：在桌面上查看今天的價格。"),
        ("all", "Pro 也會讓離線副本保持最新，並透過 iCloud 同步到你的所有裝置。"),
        ("all", "另外新增：把項目置頂在「稍後」最上方，查看離線副本佔用的空間，依作者、期刊或關鍵字尋找論文。"),
        ("ios", "其他改進：價格比較更清楚，在購物 App 選的款式以自己的價格儲存，截圖搜尋全新設計，中文和日文搜尋更準確，Safari 延伸功能更可靠。"),
        ("mac", "其他改進：價格比較更清楚，在購物 App 選的款式以自己的價格儲存，中文和日文搜尋更準確，Safari 延伸功能更可靠。"),
    ],
    "ja": [
        ("all", "オフラインで読める：保存した記事や PDF を、広告のないすっきりしたリーダーで。飛行機の中でも。"),
        ("all", "読みながらハイライトし、タップすればその場所に戻れます。Pro なら、ハイライトが Safari のページにも表示されます。"),
        ("all", "論文にも：数式、番号付きの式、図、表をどの文字サイズでもきれいに表示。読み終わるまでの時間もわかります。"),
        ("mac", "リーダーは専用のウインドウで開き、サイズ変更やフルスクリーンも自由です。"),
        ("ios", "本のスキャン：テキストをきれいな PDF や Markdown に書き出したり、コピーしたりできます。"),
        ("all", "再入荷通知（Pro）：売り切れの商品が買えるようになったら、すぐにお知らせします。"),
        ("ios", "「チェック中」ウィジェット（Pro）：今日の価格をホーム画面とロック画面に。"),
        ("mac", "「チェック中」ウィジェット（Pro）：今日の価格をデスクトップに。"),
        ("all", "Pro なら、オフラインコピーを最新の状態に保ち、iCloud ですべてのデバイスに。"),
        ("all", "そのほかの新機能：「あとで」の一番上にピンで固定、オフラインコピーの容量を確認、論文を著者・ジャーナル・キーワードで検索。"),
        ("ios", "さらに改善：わかりやすくなった価格比較、ショッピングアプリで選んだバリエーションを価格ごと保存、新しくなったスクリーンショット検索、中国語と日本語の検索精度の向上、より安定した Safari 機能拡張。"),
        ("mac", "さらに改善：わかりやすくなった価格比較、ショッピングアプリで選んだバリエーションを価格ごと保存、中国語と日本語の検索精度の向上、より安定した Safari 機能拡張。"),
    ],
    "de": [
        ("all", "Offline lesen: Gespeicherte Artikel und PDFs öffnen in einem klaren Reader ohne Werbung, auch im Flugzeug."),
        ("all", "Beim Lesen markieren und per Tipp zur Markierung zurückspringen. Mit Pro erscheinen deine Markierungen auch auf der Seite in Safari."),
        ("all", "Gemacht für Papers: Formeln, nummerierte Gleichungen, Abbildungen und Tabellen in jeder Textgröße, mit der restlichen Lesezeit."),
        ("mac", "Der Reader öffnet sich in einem eigenen Fenster: Größe ändern oder Vollbild."),
        ("ios", "Buchseiten-Scans: Text als sauberes PDF oder Markdown exportieren oder kopieren."),
        ("all", "Wieder verfügbar (Pro): Erfahre sofort, wenn ein ausverkauftes Produkt wieder erhältlich ist."),
        ("ios", "Widget „Beobachtet“ (Pro): die heutigen Preise auf dem Home- und Sperrbildschirm."),
        ("mac", "Widget „Beobachtet“ (Pro): die heutigen Preise auf deinem Schreibtisch."),
        ("all", "Pro hält deine Offline-Kopien aktuell und per iCloud auf all deinen Geräten."),
        ("all", "Außerdem neu: Einträge oben in „Später“ anheften, sehen, wie viel Speicher Offline-Kopien belegen, und Papers nach Autor, Zeitschrift oder Stichwort finden."),
        ("ios", "Außerdem besser: ein übersichtlicherer Preisvergleich, in Shopping-Apps gewählte Varianten mit eigenem Preis, eine neu gestaltete Bildschirmfoto-Suche, bessere Suche auf Chinesisch und Japanisch und eine zuverlässigere Safari-Erweiterung."),
        ("mac", "Außerdem besser: ein übersichtlicherer Preisvergleich, in Shopping-Apps gewählte Varianten mit eigenem Preis, bessere Suche auf Chinesisch und Japanisch und eine zuverlässigere Safari-Erweiterung."),
    ],
    "fr": [
        ("all", "Lecture hors ligne : vos articles et PDF enregistrés s'ouvrent dans un lecteur épuré, sans pub, même en avion."),
        ("all", "Surlignez en lisant et touchez un surlignage pour y revenir. Avec Pro, vos surlignages s'affichent aussi sur la page dans Safari."),
        ("all", "Fait pour les articles scientifiques : formules, équations numérotées, figures et tableaux à toute taille de texte, avec le temps de lecture restant."),
        ("mac", "Le lecteur s'ouvre dans sa propre fenêtre : redimensionnez-la ou passez en plein écran."),
        ("ios", "Pages de livre scannées : exportez le texte en PDF épuré ou en Markdown, ou copiez-le."),
        ("all", "De retour en stock (Pro) : soyez averti dès qu'un produit épuisé est de nouveau disponible."),
        ("ios", "Widget Suivi (Pro) : les prix du jour sur l'écran d'accueil et l'écran verrouillé."),
        ("mac", "Widget Suivi (Pro) : les prix du jour sur votre bureau."),
        ("all", "Pro garde aussi vos copies hors ligne à jour, et dans iCloud sur tous vos appareils."),
        ("all", "Aussi nouveau : épinglez en haut de Plus tard, voyez l'espace pris par les copies hors ligne, et trouvez les articles scientifiques par auteur, revue ou mot-clé."),
        ("ios", "Également amélioré : une comparaison de prix plus claire, les variantes choisies dans les apps de shopping enregistrées avec leur prix, une recherche de captures d'écran repensée, une meilleure recherche en chinois et en japonais, et une extension Safari plus fiable."),
        ("mac", "Également amélioré : une comparaison de prix plus claire, les variantes choisies dans les apps de shopping enregistrées avec leur prix, une meilleure recherche en chinois et en japonais, et une extension Safari plus fiable."),
    ],
    "es": [
        ("all", "Lectura sin conexión: tus artículos y PDF guardados se abren en un lector limpio y sin anuncios, incluso en el avión."),
        ("all", "Resalta mientras lees y toca un resaltado para volver a él. Con Pro, tus resaltados también aparecen en la página en Safari."),
        ("all", "Hecho para papers: fórmulas, ecuaciones numeradas, figuras y tablas a cualquier tamaño de texto, con el tiempo de lectura restante."),
        ("mac", "El lector se abre en su propia ventana: cámbiala de tamaño o ponla a pantalla completa."),
        ("ios", "Páginas de libros escaneadas: exporta el texto como PDF limpio o Markdown, o cópialo."),
        ("all", "De nuevo disponible (Pro): entérate en cuanto un producto agotado vuelva a estar a la venta."),
        ("ios", "Widget En seguimiento (Pro): los precios de hoy en la pantalla de inicio y en la pantalla bloqueada."),
        ("mac", "Widget En seguimiento (Pro): los precios de hoy en tu escritorio."),
        ("all", "Pro también mantiene al día tus copias sin conexión, y en iCloud en todos tus dispositivos."),
        ("all", "También nuevo: fija elementos arriba en Más tarde, mira cuánto espacio ocupan las copias sin conexión y busca papers por autor, revista o palabra clave."),
        ("ios", "También mejorado: una comparación de precios más clara, las variantes elegidas en apps de compras guardadas con su propio precio, una búsqueda de capturas rediseñada, mejor búsqueda en chino y japonés, y una extensión de Safari más fiable."),
        ("mac", "También mejorado: una comparación de precios más clara, las variantes elegidas en apps de compras guardadas con su propio precio, mejor búsqueda en chino y japonés, y una extensión de Safari más fiable."),
    ],
}

# Custom product pages: each has its own promotional text (170 characters) in every
# language. Name, subtitle, description and keywords are the app's own.
CPP = {
    "read_later": dict(title="Read later", ppid="9c3d4a3e-5dcc-4649-8387-bca67e253e48", promo={
        "en": "Find any saved article by a word inside it. Read offline in an ad-free Reader, highlight as you read, and scan book pages into a clean PDF. No account needed.",
        "zh-Hans": "用文章里的任意一个词找回保存的文章。在无广告的阅读器里离线阅读、边读边高亮，还能把书页扫描成整洁的 PDF。无需账号。",
        "zh-Hant": "用文章裡的任何一個詞找回儲存的文章。在無廣告的閱讀器裡離線閱讀、邊讀邊標記重點，還能把書頁掃描成整潔的 PDF。無需帳號。",
        "ja": "保存した記事は本文のひと言で見つかります。広告のないリーダーでオフラインでも読めて、読みながらハイライト。本のページもきれいな PDF に。アカウント不要。",
        "de": "Finde jeden gesicherten Artikel über ein Wort darin. Lies offline im werbefreien Reader, markiere beim Lesen und scanne Buchseiten als sauberes PDF. Ohne Konto.",
        "fr": "Retrouvez un article enregistré par un mot qu'il contient. Lisez hors ligne sans pub, surlignez, et scannez des pages de livre en PDF épuré. Sans compte.",
        "es": "Encuentra un artículo guardado por una palabra de su texto. Lee sin conexión y sin anuncios, resalta al leer y escanea páginas de libros como PDF limpio. Sin cuenta.",
    }),
    "price_tracker": dict(title="Price tracker", ppid="227a9309-93bd-4f50-8ed7-baaa12017096", promo={
        "en": "Not just one store: save a product from any shop or app. With Pro, get an alert when its price drops or it's back in stock, and see today's prices in the widget.",
        "zh-Hans": "不限一家店：任何店铺、任何 App 的商品都能保存。开通 Pro 后，降价或补货时通知你，小组件里还能看到今天的价格。",
        "zh-Hant": "不限一家店：任何商店、任何 App 的商品都能儲存。開通 Pro 後，降價或補貨時通知你，小工具裡還能看到今天的價格。",
        "ja": "ひとつのショップに限りません。どのショップやアプリの商品も保存でき、Proなら値下がり・再入荷をお知らせ。ウィジェットで今日の価格も。",
        "de": "Nicht nur ein Shop: Speichere Produkte aus jedem Shop und jeder App. Mit Pro kommt ein Alarm bei Preissenkung oder Wiederverfügbarkeit; das Widget zeigt die Preise.",
        "fr": "Pas qu'une boutique : enregistrez un produit de n'importe quelle boutique ou app. Avec Pro, alerte si le prix baisse ou s'il revient en stock, et prix du jour en widget.",
        "es": "No solo una tienda: guarda productos de cualquier tienda o app. Con Pro, te avisa si baja de precio o vuelve a haber, y el widget muestra los precios de hoy.",
    }),
    "compare_prices": dict(title="Compare prices", ppid="8a33e062-deba-4401-b107-621d39eaf5f3", promo={
        "en": "Save the same product from several shops. With Pro, see them side by side, cheapest first, and get an alert when a price drops or it's back in stock.",
        "zh-Hans": "从多家店铺保存同一件商品。开通 Pro 后可并排比较，最便宜的排在最前，降价或补货时第一时间收到提醒。",
        "zh-Hant": "從多家商店儲存同一件商品。開通 Pro 後可並排比較，最便宜的排最前，降價或補貨時第一時間收到通知。",
        "ja": "同じ商品を複数のショップから保存。Proなら並べて比較し、いちばん安い順に表示。値下がりや再入荷もお知らせします。",
        "de": "Speichere dasselbe Produkt aus mehreren Shops. Mit Pro vergleichst du sie nebeneinander, günstigstes zuerst, mit Alarm bei Preissenkung oder Verfügbarkeit.",
        "fr": "Enregistrez le même produit dans plusieurs boutiques. Avec Pro, comparez-les côte à côte, le moins cher en premier, avec une alerte si le prix baisse ou s'il revient.",
        "es": "Guarda el mismo producto de varias tiendas. Con Pro, compáralos uno al lado de otro, el más barato primero, con aviso si baja de precio o vuelve a haber.",
    }),
    "book_scan": dict(title="Book scan", ppid="(create in App Store Connect)", promo={
        "en": "Scan book pages into a clean PDF or Markdown, with text you can search, highlight and copy into your notes. Several pages per scan with Pro.",
        "zh-Hans": "把书页扫描成整洁的 PDF 或 Markdown，文字可以搜索、高亮，也能拷贝到你的笔记里。开通 Pro 可一次扫描多页。",
        "zh-Hant": "把書頁掃描成整潔的 PDF 或 Markdown，文字可以搜尋、做重點標記，也能拷貝到你的筆記裡。開通 Pro 可一次掃描多頁。",
        "ja": "本のページをスキャンして、きれいな PDF や Markdown に。テキストは検索・ハイライトでき、メモにコピーできます。Pro なら一度に複数ページ。",
        "de": "Scanne Buchseiten als sauberes PDF oder Markdown, mit Text zum Durchsuchen, Markieren und Kopieren in deine Notizen. Mehrere Seiten pro Scan mit Pro.",
        "fr": "Scannez des pages de livre en PDF épuré ou en Markdown, avec un texte à chercher, surligner et copier dans vos notes. Plusieurs pages par scan avec Pro.",
        "es": "Escanea páginas de libros como PDF limpio o Markdown, con texto que puedes buscar, resaltar y copiar en tus notas. Varias páginas por escaneo con Pro.",
    }),
    "trips": dict(title="Trips", ppid="05c5045e-1db0-407a-80db-bd37aee07452", promo={
        "en": "Save tickets and itineraries from any app. Laterwise turns them into trips with dates and destinations, and reminds you before you go.",
        "zh-Hans": "从任何 App 保存车票、机票和行程。留一手会把它们整理成带日期和目的地的旅程，并在出发前提醒你。",
        "zh-Hant": "從任何 App 儲存車票、機票和行程。留一手會把它們整理成有日期和目的地的旅程，並在出發前提醒你。",
        "ja": "どのアプリからでもチケットや旅程を保存。日付と行き先のある旅にまとめ、出発前にお知らせします。",
        "de": "Speichere Tickets und Reisepläne aus jeder App. Laterwise macht daraus Reisen mit Datum und Ziel und erinnert dich vor der Abfahrt.",
        "fr": "Enregistrez billets et itinéraires depuis n'importe quelle app. Laterwise en fait des voyages avec dates et destinations, et vous le rappelle avant le départ.",
        "es": "Guarda billetes e itinerarios desde cualquier app. Laterwise los convierte en viajes con fechas y destinos, y te lo recuerda antes de salir.",
    }),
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
    for key, page in CPP.items():
        promo = page["promo"].get(lang)
        if promo is None or len(promo) > LIMITS["promo"]:
            problems.append(f"{lang} cpp {key} {len(promo) if promo else 'missing'}")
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
