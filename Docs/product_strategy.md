# Laterwise — Product Strategy

*Formerly "Intelimark"; §6 explains the rename.*

This document decides **what makes the app worth choosing** in a crowded
"save anything + AI" category, and turns that into positioning, signature
features and a name. The feature list lives in `prd.md`; the technical design
lives in `architecture.md`.

---

## 1. The problem with the category

Every competitor (mymind, Raindrop, Readwise Reader, Matter, Fabric, and a
long tail of 2026 indie apps such as Tote, Aside, Save AI and Skreenly) solves
the same half of the problem:

> **Save → organize → search.**

With Apple's Foundation Models framework free to every developer, that half
is now a commodity. "AI describes your screenshot and tags it" is a weekend
project, and Apple's own iOS 27 Siri, Visual Intelligence and Photos search
already find things by their content.

The half nobody owns is the reason people save things in the first place:

> **Save → *remember why* → *come back at the right moment* → *get it done*.**

Users don't lack storage. They lack **follow-through**. The real failure mode
of every bookmark app is the *save-and-forget graveyard*: thousands of items,
no outcome. That is also why these apps churn.

## 2. Positioning

**One-liner:** *The saving app that gets things done.*

**Taglines (pick one for the App Store subtitle):**
- *Save with purpose.*
- *From saved to done.*
- *Saves that come back when they matter.*

**Category we claim:** not "bookmark manager", not "second brain", but
**"intent-driven saving"**: every saved item has a *why*, a *when* and a
*what's next*.

**We are not:** a read-later reader, a note-taking app, a public mood board, or
a team knowledge base.

## 3. Three pillars

| Pillar | Promise | Why competitors can't easily copy it |
|---|---|---|
| **1. Remember why** | Every save carries an intent (*read, buy, try, go, decide, reference, for someone*) and an optional note, set in one tap or inferred by AI. | It's a product philosophy, not a feature. It changes the data model, the UI and the notifications. Bolting it onto a tag-based app doesn't work. |
| **2. Comes back at the right moment** | Saves resurface by **time** (event dates, deadlines, sale ends), **place** (near a saved restaurant/shop), **calendar** (a trip next week → its saves), and a **weekly review**. | Needs deep, on-device Apple integration (Core Location monitoring, EventKit, notifications, App Intents). Cross-platform web apps can't do this well. |
| **3. Piles become plans** | AI groups related saves and turns each group into a **Brief**: overview, **comparison table** (hotels, products, apartments), checklist, and next actions synced to Reminders. | Structured extraction (schema.org data + guided generation) per item type is real engineering work; most competitors stop at a summary. |

Foundation for all three: **private by design.** Processing happens on-device
or in Apple Private Cloud Compute. There's no account, no server of ours, and
the App Store privacy label says *Data Not Collected*.

## 4. Signature features (the "screenshot-able" moments)

These are the features to build the App Store screenshots, the launch video
and press pitch around. Each is demonstrable in under 10 seconds.

1. **"Why did you save this?" chips** in the share sheet. One tap, then done.
   Weeks later the item opens with *"You saved this to **try** — for
   Saturday's dinner"*.
2. **Moments.** A notification as you walk past the ramen place you saved
   three months ago. A reminder the day before the concert whose screenshot
   you saved. *"Your Kyoto trip is in 5 days — 14 saves, 3 open actions."*
3. **Compare.** Save four hotel pages; the group shows a table: price, area,
   rating, cancellation policy, with a "Decide" action.
4. **Screenshot Rescue (onboarding hook).** First launch: *"You have 2,341
   screenshots. Let's sort them."* Within a minute the user sees their
   receipts, tickets, recipes, quotes and products grouped. They can file the
   keepers and delete the rest from Photos. This solves the *empty-library*
   problem every competitor has on day one and creates an immediate "wow".
5. **Highlights that live on the page.** With the Safari extension, saved
   highlights reappear on the web page when the user returns, and tapping an
   item from the app scrolls straight to the highlight (text fragments).
6. **Friday Recap (1.1).** *"Your weekly report is ready."* AI sessions from
   ChatGPT, Claude, Gemini and Claude Code, plus the saves and actions of the
   same week, grouped into workstreams and drafted as a report in which every
   line cites its source. See `ai_sessions_spec.md`.
7. **Done.** Items and groups can be *completed*. A monthly recap shows what
   you acted on, not just what you hoarded. Unacted, unopened saves fade
   to an archive after a configurable period instead of piling up.

## 5. Go-to-market notes

- **Launch audience:** planners (trips, home projects, gifts, shopping
  decisions) and knowledge workers/students. Planning use cases demo best
  (Moments + Compare) and have obvious "done" states.
- **Second persona (1.1 "Work"):** people who do one task across several AI
  tools and owe a weekly or monthly report. Saving AI chats is already a
  commodity (free Chrome extensions, ChatsRecall); **turning them, across
  tools, into a cited report** is not. A Friday report is a recurring,
  deadline-driven habit, and this audience pays.
- **Displaced users:** Pocket (closed 2025) and Omnivore (closed 2024)
  refugees. Offer import from Pocket CSV, Raindrop, Netscape bookmark HTML and
  Safari Reading List export.
- **Apple-native bias:** Liquid Glass design, widgets, Control Center
  control, Action button, Shortcuts, Spotlight and Siri on day one. Apple
  features apps that adopt new platform tech, which is the cheapest marketing
  available to an indie.
- **Pricing:** free tier keeps **capture, search and the library unlimited**
  (never hold users' data hostage); **Pro** unlocks the action layer: Moments,
  Briefs and Compare, unlimited smart groups, Ask, Reminders sync and
  archiving. Indicative: $3.99/mo, $29.99/yr, lifetime option at launch. Cost
  per user is about $0 (on-device AI, PCC free below 2M first-time downloads,
  CloudKit sync).
- **Never block a save.** A product also saved from another shop is saved like any
  other; comparing the two is Pro, offered on the group's page and, as a sheet, at
  most once per comparison and once a week. Highlights aren't counted or limited.
  Pro adds convenience to capture, not permission: a whole book scan as one item is
  Pro, while Free saves a page per scan, every page it wants.
- **Free trial: 14 days, on the yearly plan only.** Pro's value shows over days
  (a price that drops, a reminder that rings, a week's review), so a trial needs
  time to prove itself: RevenueCat's data has trials of 17+ days converting at
  about 42% at the median against about 26% for 4 days or less, and short trials
  are cancelled straight away far more often. Fourteen days covers two price checks
  a week apart and two weekly reviews without pushing the first payment past what a
  person remembers deciding. Monthly has no trial: it's already the low-commitment
  way in, and a trial there teaches people to wait. Lifetime has none. The paywall
  says the trial's terms in words above the plans. No "skip the trial, pay now for
  15% off": the App Store gives each person one introductory offer per subscription
  group, so it needs a second yearly product; two yearly prices make the price
  look negotiable and split the decision, and yearly already costs about 37% less
  than twelve months. Later levers instead: win-back offers for lapsed
  subscribers, and offer codes for campaigns.
- **Languages:** English, Simplified Chinese, Japanese, German, French and Spanish
  (one Spanish for Spain and Latin America). Japan and Germany are among the App
  Store's highest-paying markets, and both reward an app that keeps data on the
  device; French and Spanish reach France, Spain, Mexico and the rest of Latin
  America. What's read from pictures (book pages, price tags) is read in all six,
  each tag's own words for its unit, old and member prices.
- **Fake-door test before building:** landing page with "From saved to done"
  plus the Moments/Compare mockups; measure email sign-ups.

## 6. App name

**Decision: Nextmark.** The checklist below is still open.

### Why "Intelimark" should change

1. **Trademark risk.** Intel Corporation routinely opposes marks that start
   with *INTEL*: INTELCOM (2009), INTELOGIX (2011), INTELAGILE (2019),
   CHECKINTEL (2018) and FLASHINTEL (2024) are all on the USPTO TTAB docket.
   *INTELIMARK*, a software mark in a computing class, fits that pattern
   exactly. Losing the name after launch is far more expensive than changing
   it now.
2. **Spelling.** Users will type *Intelli*mark (double L) and won't find it.
3. **It describes the technology, not the benefit.** "Intelli-" reads as
   2010s marketing, and AI is no longer a differentiator; follow-through is.
4. **"-mark" says bookmark.** Bookmarks are the old mental model we're trying
   to move people away from.

### Candidates

| Name | Story | Notes |
|---|---|---|
| **Laterwise** ★ | A bookmark that knows its *next* step. Continuity with "Intelimark". | Recommended. Quick App Store search found no app with this name. Clear, easy to spell, and the subtitle can carry the meaning: *Laterwise — From saved to done.* |
| **Ripen** | Saves ripen into plans; they come back when they're ready. | Distinctive, one word, warm brand (fruit icon). No link-saving app found by that name. Less self-explanatory. |
| **Tuck** | *Tuck it away. It comes back when you need it.* | Short and friendly; likely crowded for trademarks and domains. |
| **Boomerang-style** (e.g. *Comeback*, *Returnly*) | Saves come back to you. | Strong match to Moments, weaker on "plans". *Boomerang* itself is taken (email). |
| **Purpose / Why** coinages (e.g. *Whysave*) | The intent pillar. | Memorable but awkward to say. |

### In Chinese and Japanese

A Latin name is hard to remember, say and search in Chinese and Japanese, so the app
has a name of its own there; German, French and Spanish keep Laterwise.

| Language | Under the icon (display name) | App Store name (30 characters at most) | App Store subtitle |
|---|---|---|---|
| Simplified Chinese | 留一手 | 留一手：保存·整理·提醒 | 收藏网页、截屏和商品，到点提醒你 |
| Japanese | あとで使う | あとで使う：保存・整理・通知 | 保存したものを、ちょうどいい時に |

- **留一手** ("keep one in hand"): an everyday phrase for keeping something back for
  later, short enough for the home screen and easy for Siri. It can also mean holding
  back a trick, which reads as knowing, not sly, for an app that keeps things for you.
- **提醒, not 通知**: 提醒 is *remind*, what the app does at the right moment; 通知 is a
  system notice. **慢慢来** ("take your time") is a mood and says nothing of what the
  app does: the subtitle should, since it's searched.
- **あとで使う** ("to use later") matches the Later list's own name, あとで.
- In sentences and menus the name is quoted, as Apple's own text quotes an app's
  name made of words ("在“访达”中显示"): 用“留一手”保存, 「あとで使う」に保存; within
  a quotation, ‘留一手’ and 『あとで使う』. Not under the icon, nor in "留一手 Pro".
- The display names come from each target's `InfoPlist.strings`, and the apps' text from
  the String Catalog. The App Store name and subtitle are set in App Store Connect.
- No app is named 留一手 on the App Store in China (checked October 2026). For あとで使う
  a web search found none of that name, only near ones (あとでやる, あとで読む,
  あとでみるリマインダー); App Store Connect says for certain when the name is reserved.
  Still to check: CNIPA and JPO trademark searches.

### Before committing to a name
- [ ] USPTO search (classes 9 and 42) plus EUIPO and CNIPA if launching in China
- [ ] App Store Connect: reserve the name (create the app record)
- [ ] `.app` / `.com` domain and social handles
- [ ] Say it out loud: Siri must transcribe it correctly ("Hey Siri, save to Laterwise")

The code modules use neutral names with no product name (`Capture`,
`Library`, `Intelligence`…; see `architecture.md` §10), so a future rename only
touches the app targets, bundle IDs, display names and marketing copy.
