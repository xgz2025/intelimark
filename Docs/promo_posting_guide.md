# Laterwise promo videos: posting guide

Post these only once the Mac app, the in-app purchases and the subscriptions are all approved, and Laterwise shows up in App Store search. Focus markets for this launch: **US, China mainland and Japan**.

The videos are rendered by `scripts/promo` (`promo.py --final`, then `cover.py`; the TikTok short cuts by `tiktok.py`).

## Files per language

| File | Format | Post to |
|---|---|---|
| `Laterwise_hero_<lang>.mp4` | 9:16, 1080×1920, 60 fps, 31 s (Chinese 33 s) | TikTok, Douyin, YouTube Shorts, Instagram Reels, RedNote, X |
| `Laterwise_money_<lang>.mp4` | 9:16, 1080×1920, 60 fps, 17 s (Chinese 19 s) | Same platforms. The price-comparison story, the most shareable |
| `Laterwise_youtube_<lang>.mp4` | 16:9, 3840×2160 (4K), 60 fps, 38 s (Chinese 39 s) | YouTube (main channel video) |
| `…_sfx-only.mp4` (9:16 films only) | Same video with sound effects only | TikTok, Douyin, Instagram: add a trending sound in the app |
| `…_cover.png` | 1080×1920 | Cover for the 9:16 videos |
| `Laterwise_youtube_<lang>_thumbnail.jpg` | 1280×720 | YouTube custom thumbnail |

`<lang>` is `en`, `zh` (Simplified Chinese) or `ja`.

**Sound.** All the music and sound effects were synthesised for these videos, mastered to −14 LUFS. No samples or licensed tracks are used, so there is nothing for a copyright claim to match.

**Badge.** The App Store badge is Apple's official English artwork in all three languages. Apple publishes localised versions at https://tools.applemarketingtools.com. Save them as `scripts/promo/badges/badge_zh.png` and `badge_ja.png`, then re-render.

**Upload.** Always upload the original files. Never re-upload a video downloaded from another platform: Instagram and RedNote show watermarked videos to fewer people.

## Which platform for which market

| Market | Platforms | App Store link from the post? |
|---|---|---|
| US | TikTok, Instagram Reels, YouTube Shorts and YouTube, X | TikTok: in bio (needs a Business account or 1,000 followers). Instagram: in bio. YouTube: in the description. X: in a reply |
| China mainland | Douyin, RedNote (小红书) | No links. Say "App Store 搜「留一手」" |
| Japan | X, Instagram Reels, TikTok, YouTube Shorts | Instagram: in bio. X: in a reply. TikTok: in bio |

## Schedule

| Day | What |
|---|---|
| 0 (launch) | Hero videos on every platform, in the evening local time (19:00–22:00). Start Apple Search Ads the same day |
| 3 | Money videos on every platform |
| Seasonal | Double 11 is on 11 November (China) and Black Friday is on 27 November, with Cyber Monday on 30 November (US). If the launch lands near either, post the money video in that week, with #双十一 or #BlackFriday. People compare prices most then |

Reply to every comment in the first hour after posting. Early replies lift distribution on all of these platforms.

---

## Instagram Reels

Upload the 9:16 file as a Reel, choose the cover from `…_cover.png` (the 3:4 grid crop keeps the words), and set the bio link to the App Store page. Use 3–5 hashtags.

### English: hero

> You save it. You forget it. Sound familiar? 🫠
>
> Laterwise brings your saves back right when they matter:
> ✈️ a reminder before your flight
> 🏷️ the cheapest shop, first
> 🖍️ highlights that stay on the page
> 📚 that paper, tonight
>
> Free on iPhone, iPad & Mac. Link in bio 📲
>
> #productivity #iphoneapps #appstore #savemoney #organization

### English: money

> Same Apple Watch. 5 shops. $26 apart. 👀
>
> Share any product to Laterwise: it groups the same item and puts the cheapest first. Turn on Auto Price Watch (Pro) to hear when it drops.
>
> Free on iPhone, iPad & Mac · link in bio
>
> #savemoney #shoppinghacks #iphonetips #dealalert #budgeting

### Japanese: hero

> 保存して、そのまま忘れてない？🫠
>
> 「あとで使う」は、保存したものを“必要な時”に戻してくれるアプリ。
> ✈️ 出発前にフライトをリマインド
> 🏷️ 最安値のショップが一番上に
> 🖍️ ハイライトはページにそのまま
> 📚 論文は明日の朝、忘れずに
>
> iPhone・iPad・Macで無料。プロフィールのリンクから📲
>
> #iPhoneアプリ #神アプリ #仕事効率化 #節約術 #おすすめアプリ

### Japanese: money

> 同じiPhoneなのに、3ショップで¥36,100の差👀
>
> 共有するだけで同じ商品をまとめて、最安値を一番上に。自動価格チェック（Pro）で値下がりもお知らせ。
>
> iPhone・iPad・Macで無料｜リンクはプロフィールから
>
> #節約術 #iPhone便利機能 #買い物上手 #神アプリ #おすすめアプリ

---

## RedNote (小红书): China mainland

Post the Chinese videos as video notes. RedNote shows the title in the feed: keep it under 20 characters with the hook first. Use a 3:4 cover: crop `…_cover.png` to 1080×1440 around its words.

- No URLs, QR codes or other platforms' names in the note: RedNote limits the reach of notes that send people elsewhere. "App Store 搜「留一手」" is fine.
- Avoid absolute advertising words such as 最好, 第一名 or 全网最低. "最低价排第一" describes how the list is sorted, which is fine.

**Post only the two Douyin cuts here** (`out/Douyin/Laterwise_douyin_shots_zh.mp4` and `…_highlight_zh.mp4`). RedNote and Douyin treat a video that shows other shops' pages (Taobao, JD, Amazon…) as an ad for those shops. So don't post the hero or money videos, or a price cut, on either platform, and don't name shops in the note's text. The two cuts show no shop's page or item, even in their camera roll's screenshots.

### Shots

**标题：** 你相册里有多少张截图？

> 说好“以后再看”的截图，一次都没再打开过……😇
>
> 现在用「留一手」，存下的东西会在需要的时候自己回来：
> ✈️ 机票存进来，起飞前提醒
> 📚 想读的论文，第二天早上提醒你读
> 📱 iPhone / iPad / Mac 都能用，整理全在你的设备上
>
> 评论区报一下你的截图数量👇
> App Store 搜「留一手」免费下载～
>
> #截图 #效率工具 #iPhone技巧 #宝藏App #收纳整理

### Highlight

**标题：** 别再截图保存文章了

> 看到好文章就截图？下次根本找不到😅
>
> 用「留一手」直接在网页上划重点，下次打开，重点都还在原处🖍️
> 你是截图党还是收藏党？评论区说说👇
>
> App Store 搜「留一手」免费下载～
>
> #学习方法 #读书笔记 #效率工具 #iPhone技巧 #宝藏App

---

## X: US and Japan

Upload the 9:16 video natively. X shows posts with links to fewer people, so post the App Store link as the first reply to your own post, not in the post itself. Use 1–2 hashtags at most. Japanese characters count double toward X's 280 limit; every post below fits.

### English: hero

> You save everything. Then forget it all.
>
> Laterwise brings your saves back when they matter: a reminder before your flight, the cheapest shop first, highlights right on the page.
>
> Free on iPhone, iPad & Mac 👇 #productivity

### English: money

> Same Apple Watch. 5 shops. $26 apart. 😳
>
> Share any product to Laterwise and it puts the cheapest first. Auto Price Watch (Pro) tells you when it drops.
>
> Free on iPhone, iPad & Mac 👇

First reply, for both: `Get Laterwise on the App Store: <App Store link>`

### Japanese: hero

> とりあえず保存して、二度と見ない…あるある😅
>
> 「あとで使う」なら、出発前のリマインド、最安値ショップの比較、ページ上のハイライトまで、必要な時に戻ってきます。
>
> iPhone・iPad・Macで無料👇 #iPhoneアプリ

### Japanese: money

> 同じiPhoneなのに、3ショップで¥36,100の差😳
>
> 共有するだけで同じ商品をまとめて、最安値を一番上に。自動価格チェック（Pro）で値下がりもお知らせ。
>
> iPhone・iPad・Macで無料👇 #節約術

最初のリプライ（両方共通）：`App Storeでダウンロード：<App Storeリンク>`

---

## TikTok and YouTube Shorts: English

### Hero

> Your saved stuff, finally useful. Laterwise reminds you before your flight, finds the cheapest shop, and keeps your highlights right on the page. Free on iPhone, iPad & Mac 📲
> #productivity #iphonetips #appstore #savemoney #studytok #lifehack

### Money

> Same watch, 5 shops, $26 apart. Share any product to Laterwise and it puts the cheapest first 💸
> #savemoney #shoppinghack #iphonetips #dealsfinder #budgeting #appstore

Pinned comment: `Search "Laterwise" on the App Store — free on iPhone, iPad & Mac.`

On Shorts, add `#shorts`.

## Douyin (抖音): China mainland

Post only the two cuts in `out/Douyin/` (`scripts/promo/tiktok.py shots_zh highlight_zh`): see the note under RedNote. Not the hero or money videos, and no price cut. Post the `_sfx-only` version with a sound from Douyin's own library. They open the same way as the TikTok cuts: hook line at the first frame, the app named at the end beside a question.

### Shots

> 说好“以后再看”的截图，你一次都没再看过吧💀 现在它们会在需要的时候自己回来：机票起飞前提醒、论文第二天早上提醒你读。你相册里有多少张截图？
> #截图 #效率工具 #iPhone技巧 #宝藏App #收纳整理 #苹果App

置顶评论：`报一下你的截图数量👇（App Store 搜「留一手」，免费）`

### Highlight

> 别再截图保存文章了！直接在网页上划重点，下次打开重点都还在原处。你是截图党还是收藏党？
> #学习方法 #读书笔记 #效率工具 #iPhone技巧 #宝藏App #苹果App

置顶评论：`截图党还是收藏党？👇（App Store 搜「留一手」，免费）`

## TikTok and YouTube Shorts: Japanese

### Hero

> 保存したまま忘れてない？「あとで使う」なら、出発前のリマインド、最安値ショップの比較、ページ上のハイライトまで。iPhone・iPad・Macで無料📲
> #iPhone便利機能 #神アプリ #おすすめアプリ #仕事効率化 #節約術 #Mac

### Money

> 同じiPhoneなのに3ショップで¥36,100の差。共有するだけで最安値が一番上に💡
> #節約術 #iPhone便利機能 #神アプリ #お買い物 #おすすめアプリ

固定コメント：`App Storeで「あとで使う」を検索（iPhone・iPad・Mac 無料）`

## TikTok short cuts: three hooks to test (English and Japanese)

The first hero videos held only 22% (English) and 11% (Japanese) of viewers past 3 seconds. They opened on a pile of small screenshots with a vague line, and showed the logo at 3 seconds. Both read as an ad. `scripts/promo/tiktok.py` renders shorter cuts made for the first 3 seconds:

- **Full screen:** the phone's own screen fills the frame, like a creator's screen recording, not a phone on a branded background.
- **Hook on the first frame:** a specific line is already on screen at the first frame, over the payoff itself. Nothing fades in.
- **App named last:** Laterwise appears only at the end, beside a question people answer in the comments.
- **Loops:** 10–12 seconds, ending on the screen it began with, so it loops.

| File (`out/TikTok/<language>/`) | Hook | Comment prompt |
|---|---|---|
| `Laterwise_tiktok_price_<lang>.mp4` | the same product, cheaper at another shop ($26 / ¥36,100) | Which shop would you have bought from? |
| `Laterwise_tiktok_shots_<lang>.mp4` | screenshots saved "for later" and never seen again | How many screenshots do you have? |
| `Laterwise_tiktok_highlight_<lang>.mp4` | "Stop screenshotting articles, do this instead" | Screenshot or bookmark? |

Each also comes as `…_sfx-only.mp4`.

### How to post them

1. **Sound:** post the `_sfx-only` version and add a sound in TikTok's editor at 10–20%. On a Business account, choose from the Commercial Music Library. Use the full version for Spark Ads.
2. **One per day:** a different hook each day, not all three at once. Post at local peak times: US 7–9 pm Eastern, Japan 12–13 or 19–22 JST.
3. **Don't delete or repost:** keep a video that does poorly, and don't post the same file twice. Make a new hook instead.
4. **Reply in the first hour:** answer every comment, and reply to the best one with a video. A pinned comment that asks the video's question gets people answering it.
5. **Write the post text for search:** people search TikTok, so put the words they'd type in the text, as below.
6. **Wait for 500 views:** before judging a video, wait until it has at least 500 views. At 50–100 views the 3-second figure is mostly noise. Then post more of the hook that held best, with new footage or a new first line.

### English

**price**
> I almost paid $26 more for the exact same Apple Watch 😭 This iPhone app checks every shop and puts the cheapest first. Which shop would you have picked?
> #iphoneapps #savemoney #shoppinghack #amazonfinds #applewatch #iphonetips

Pinned comment: `It's called Laterwise (free on the App Store). Which shop do you usually buy from? 👇`

**shots**
> POV: your camera roll is 90% screenshots you'll "look at later" 💀 Now they come back right when I need them.
> #screenshots #productivity #iphonetips #iphoneapps #studytok #organization

Pinned comment: `Drop your screenshot count 👇 (app: Laterwise, free)`

**highlight**
> Stop screenshotting articles. Highlight right on the page and open it later exactly where you left off.
> #studytips #studytok #productivity #iphoneapps #readingtips #iphonetips

Pinned comment: `Team screenshot or team bookmark? 👇 (app: Laterwise, free)`

### Japanese

**price**
> 同じiPhoneなのに¥36,100も高く買うところだった😭 共有するだけで全ショップを最安値順に並べてくれるアプリ。みんなはどこで買う派？
> #節約術 #iPhone便利機能 #神アプリ #お買い物 #楽天 #Amazon

固定コメント：`アプリ名は「あとで使う」（無料）。いつもどこで買ってる？👇`

**shots**
> 「あとで見る」つもりのスクショ、結局一度も見返してない…あるある😇 今は必要な時に向こうから戻ってくる。
> #スクショ #あるある #iPhone便利機能 #神アプリ #整理術 #仕事効率化

固定コメント：`スクショ何枚ある？👇（アプリ：あとで使う・無料）`

**highlight**
> 記事のスクショ、もうやめて。ページに直接ハイライトして、あとで開けばそのまま残ってる。
> #勉強垢 #読書記録 #iPhone便利機能 #神アプリ #仕事効率化 #勉強法

固定コメント：`スクショ派？ブックマーク派？👇（アプリ：あとで使う・無料）`

## YouTube (16:9, 4K)

| | Title | First lines of the description |
|---|---|---|
| en | Laterwise — Save it now. It comes back when it matters. | Laterwise brings your saves back at the right moment: price comparisons that put the cheapest shop first, highlights that stay on the page, reminders before your flight, papers you actually read. On iPhone, iPad and Mac, sorted on your device. Download: <App Store link> |
| zh | 留一手｜收藏不再吃灰：比价、划重点、行程提醒 | 存下来，该用时提醒你：同款比价最低价排第一、网页划重点下次还在、机票起飞前提醒、论文今晚提醒你读。iPhone · iPad · Mac，整理全在你的设备上。下载：<App Store 链接> |
| ja | あとで使う｜保存したものを、必要な時に。 | 最安値が一番上に並ぶ価格比較、ページに残るハイライト、出発前のリマインド、明日の朝に読む論文。iPhone・iPad・Mac対応、整理はデバイス上で。ダウンロード：<App Storeリンク> |

Upload the 4K file as it is: YouTube's 4K 60 fps processing gives the sharpest result on every screen.

---

## Apple Search Ads (the $100 credit)

Start on launch day, never before the in-app purchases are approved. Use Advanced. China mainland isn't available on a personal account.

| Campaign | Countries | Keywords (exact match) | Bid | Daily budget |
|---|---|---|---|---|
| Brand | US, Japan | `laterwise`, `later wise`, `あとで使う` | $0.30–0.80 | $2 |
| Intent: US | US | `read later`, `price tracker`, `price drop alert`, `bookmark manager`, `save for later` | $1.00–1.50 | $5 |
| Intent: Japan | Japan | `あとで読む`, `価格比較`, `ブックマーク`, `値下がり` | ¥150–250 | $3 |

That's $10 a day, so the credit lasts about 10 days, through both video waves. After 2–3 days, pause any keyword that has spent more than $5 without an install. Copy the keywords that convert into the App Store keyword field at the next release.

## What to measure in the first 48 hours

- **App Store Connect:** product page views, conversion rate, downloads by source (App Store search, browse, web referrer, Apple Search Ads), per country.
- **TikTok, Instagram, Douyin and RedNote:** views, 3-second hold, completion rate, profile visits, saves.
- Whichever of the hero and money videos holds people better in its first 3 seconds should get more of your posting effort.

---

## 1.1 shorts: offline, back in stock, book scan

Rendered by `scripts/promo/shorts_1_1.py` for 1.1.0's three new stories, in English,
Japanese and Chinese. Files are in `Promo/v1_1_0/Shorts_1_1/<language>/` of the screenshots
repo, each with an `_sfx-only` version.

| File | Hook on the first frame | Comment prompt |
|---|---|---|
| `Laterwise_1.1_offline_<lang>.mp4` | Airplane mode, and the whole article still reads | Where do you read with no signal? |
| `Laterwise_1.1_restock_<lang>.mp4` | It sold out, then the back-in-stock alert popped up | What are you waiting to come back in stock? |
| `Laterwise_1.1_scan_<lang>.mp4` | A book page becomes a clean PDF and Markdown, both shown | Which book would you scan first? |

The scan cut shows the result, not just the camera: the clean PDF, then the same pages as
Markdown. It ends on "Which book would you scan first?", which asks about the feature itself
and gets comments that name books; a question like "paper books or e-books?" starts a debate
about formats instead. The restock and scan cuts say on screen which parts are Pro. The Chinese restock cut has no
price chart or comparison (no Chinese captures of them), so it's shorter; it also shows no
shop's page, so it can go on Douyin and RedNote.

### Fitting each platform's player

TikTok, RedNote, Instagram Reels and YouTube Shorts fill a phone's taller screen by enlarging
a 9:16 video and cutting its sides (about 5% each side on TikTok, up to 8% in RedNote's
full-screen player), and they put their own buttons on the right and the caption and music
at the bottom. So in these cuts:

- **The app's screen is drawn slightly inset** (86% of the frame, rounded corners, over a
  blurred copy of itself). When a platform cuts the sides, the screen fills the width but
  nothing in it is lost.
- **Words stay in the middle:** captions within the central 70% of the width, slightly left
  of centre (clear of the right-hand buttons), and nothing below 73% of the height, where
  the platforms' own text sits.
- **Covers:** RedNote's feed crops covers to 3:4; keep the hook's words in the middle of the
  first frame, as these do.

All four platforms take the same 1080×1920 file; no per-platform version is needed.

### What the most-viewed app videos do, and how these follow it

From published analyses of app videos with hundreds of thousands to millions of views on
TikTok, X, YouTube Shorts and RedNote. The videos themselves and their view counts couldn't
be checked from here, so treat this as the pattern the analyses agree on, not measured fact.

- **The first frame is the hook.** The problem and its answer are on screen within 2–3
  seconds, as a specific line over the payoff itself. All three cuts open on the result
  (the article in airplane mode, the alert, the clean page) with the line already there.
- **Plain screen recordings beat polished ads.** In one founder's count of 1,633 app videos
  on X, a plain screen recording reached 9.8 million views and a 3D-rendered ad 15.7
  thousand. These cuts are the phone's own screen, full-bleed, with no device frame.
- **One idea per video,** shown, not described. Each cut tells one story in 8–12 seconds.
- **A question people answer** brings comments, which the feeds reward. Each cut ends on
  one, with the app's name beside it, not before.
- **RedNote** notes that spread follow 痛点 → 解决方案 → 实操 → 效果 (the pain, the fix, how,
  the result), with a short title that leads with the pain, a cover with large words, and a
  list or tutorial in the text. Videos over 30 seconds with captions do better there, so on
  RedNote post the three Chinese cuts as one note, or as a carousel with screenshots.

Sources: David Attias on X (x.com/david_attisaas/status/2126692899689582804); Beto Moedano on
X (x.com/betomoedano/status/2131803435733270741); TikTok Creative Center, Top Ads and Creative
Patterns (ads.tiktok.com/business/creativecenter); admiral.media, leapwave.ai, snappai.co,
reelflood.com, getreely.co, appinstitute.com and creatify.ai on short-form app ads;
woshipm.com, zhihu.com, hailuoshe.com and redtask.cn on RedNote notes.

### How to post them

Same rules as the 1.0 short cuts above: the `_sfx-only` version with a sound added in the app,
one cut a day, reply in the first hour, judge only after 500 views. Post after 1.1 is live on
both iOS and Mac.

### English

**offline**
> Airplane mode on, and I'm still reading the whole article ✈️ Saved it once: no ads, no signal needed, highlights included. Where do you read with no signal?
> #iphoneapps #readinglist #traveltips #iphonetips #productivity #studytok

Pinned comment: `It's Laterwise (free on the App Store). Where do you read offline? 👇`

**restock**
> It sold out. Then this popped up 🔔 And the monitor I wanted dropped $300. Price and restock alerts are Pro.
> #shoppinghack #savemoney #restock #iphoneapps #iphonetips #dealsfinder

Pinned comment: `What are you waiting to come back in stock? 👇 (app: Laterwise)`

**scan**
> Book page → clean PDF + Markdown in seconds 🤯 Straight lines, no shadows, searchable text, ready for your notes app. Which book would you scan first?
> #studytok #booktok #notetaking #iphoneapps #studytips #notesapp

Pinned comment: `Which book would you scan first? 👇 (app: Laterwise, free; whole-book scans are Pro)`

### Japanese

**offline**
> 機内モードでも記事を最後まで読める✈️ 一度保存すれば広告なし・電波なしでOK、ハイライトもそのまま。電波がない時どこで読む？
> #iPhone便利機能 #神アプリ #読書記録 #旅行準備 #仕事効率化

固定コメント：`アプリ名は「あとで使う」（無料）。電波がない時どこで読む？👇`

**restock**
> 売り切れてた商品、再入荷の通知が来た🔔 欲しかったモニターも値下がり。価格・在庫の通知はProです。
> #節約術 #再入荷 #お買い物 #iPhone便利機能 #神アプリ

固定コメント：`再入荷を待ってるものは？👇（アプリ：あとで使う）`

**scan**
> 本のページが数秒できれいなPDFとMarkdownに🤯 まっすぐ・影なし・文字検索OK。そのままメモアプリへ。最初にスキャンしたい本は？
> #勉強垢 #読書記録 #ノート術 #iPhone便利機能 #神アプリ

固定コメント：`最初にスキャンしたい本は？👇（アプリ：あとで使う・無料）`

### Chinese: Douyin and RedNote

**RedNote, one note with all three cuts** (or three notes on three days)

**标题：** 没信号也能读完整篇文章

> 收藏了一堆文章，地铁上没信号就打不开？😅
>
> 用「留一手」，存一次就能离线读：
> ✈️ 飞行模式也能读完整篇，没有广告
> 🖍️ 在网页上划的重点，离线也都在
> 🔔 等的东西补货了会提醒你（Pro）
> 📖 书页一拍，变成干净的 PDF 和 Markdown
>
> 你一般在哪儿没信号还想看文章？评论区说说👇
> App Store 搜「留一手」免费下载～
>
> #离线阅读 #效率工具 #iPhone技巧 #宝藏App #读书笔记

**Douyin captions**
- offline: `飞行模式也能读完整篇文章✈️ 你在哪儿最没信号？👇 #iPhone技巧 #效率工具 #宝藏App`
- restock: `之前卖断货的，补货提醒来了🔔（价格、补货提醒为 Pro 功能）你在等什么补货？👇 #省钱 #iPhone技巧 #宝藏App`
- scan: `书页一拍秒变干净 PDF + Markdown🤯 你最想先扫哪本书？👇 #读书笔记 #学习方法 #效率工具`

Cover for RedNote: a 3:4 crop (1080×1440) of the first frame, keeping the hook's words.
