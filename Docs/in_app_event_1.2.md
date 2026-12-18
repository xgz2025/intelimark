# In-App Event: the 1.2 launch (Listen)

Draft, Dec 16 2026, reviewed Dec 18, for the 1.2 release (Listen and Export with highlights; plan in
`release_1.2.0_listen_export.md`). Field limits and rules are from Apple's In-App Events
pages (developer.apple.com/app-store/in-app-events and the App Store Connect help on
offering and submitting events), as read on Dec 16.

## 1. What Apple accepts, and the shape that follows

- **An event must be a limited-time moment.** Apple lists "general promotions that raise
  awareness about your app" as not suitable: an event "can highlight added content or
  features that are permanent or ongoing", but "should focus on a related limited-time moment
  or experience". A permanent feature on its own, "Listen is here", is the weakest case.
- **So the recommended event is "Listen Week":** for the first seven days of 1.2, everyone
  gets all of Listen: whole articles rather than the first two minutes, playing in the
  background with Lock Screen and AirPods controls, Listen to Later and the sleep timer.
  Exports stay Pro. It's a real limited-time
  experience, it lets people who don't pay feel the whole feature, and when it ends the
  paywall appears at the moment Listen has proven itself (as the 1.2 plan intends).
- **It needs one small job in 1.2** (E1 in §6): Listen's Pro parts open to everyone between
  two dates fixed in the build. Without that job, use the fallback in §4 instead.
- **Badge: Major Update**, Apple's badge for "introducing significant new features, content, or
  experiences". The week itself is the time-bound part.

## 2. Settings in App Store Connect

| Field | Value |
|---|---|
| Reference name (64, only in App Store Connect) | 1.2 launch: Listen Week |
| Badge | Major Update |
| Event purpose | Appropriate for all users (new people meet Listen, active ones try it, lapsed ones come back for it) |
| Priority | High (it's the only event) |
| In-App Purchase required | No (during the week, whole articles play without Pro) |
| Deep link | `nextmark://listen`: opens Later with Listen to Later ready (E2 in §6). A custom scheme is accepted; universal links aren't set up |
| Countries or regions | All where the app is available |
| Primary language | English (U.S.) |
| Event start | The day 1.2 is live on the App Store, local morning (e.g. 9:00); all regions' starts must fall within 48 hours of each other |
| Event end | Start + 7 days (Apple allows up to 31) |
| Publish start | 14 days before the event start, Apple's maximum, so it shows on the product page and in search early |

**Timing.** Events are reviewed together with the app version they're submitted with, so
submit the event with the 1.2 build. The event must be approved before it can show, and the
deep link only works once 1.2 is installed, so the start is the day 1.2 goes live. If the
release slips, move the event's dates before its publish start.

## 3. Text, in all seven languages

Limits: event name 30 characters (title case), short description 50, long description 120
(sentence case). All counted; none over. Apple asks for the event's own name (not a call to
action or the word "event"), a description of the experience rather than of the app, no
prices, and no claims such as "the best".

| Language | Event name | Short description | Long description |
|---|---|---|---|
| English | Listen Week | Every saved article, read aloud in full | For one week, any saved article plays start to finish for everyone: from the Lock Screen, with AirPods, even offline. |
| 简体中文 | 朗读周 | 收藏的文章，完整朗读给你听 | 活动这一周，任何收藏的文章都能从头听到尾，人人可用：锁屏上就能控制，AirPods 也行，离线也能听。 |
| 繁體中文 | 朗讀週 | 收藏的文章，完整朗讀給你聽 | 活動這一週，任何收藏的文章都能從頭聽到尾，人人可用：鎖定畫面就能控制，AirPods 也行，離線也能聽。 |
| 日本語 | 「聴く」ウィーク | 保存した記事を、最後まで読み上げ | この1週間、保存したどの記事も最後まで、誰でも聴けます。ロック画面やAirPodsで操作でき、オフラインでも大丈夫。 |
| Deutsch | Vorlesewoche | Gespeicherte Artikel, ganz vorgelesen | Eine Woche lang wird jeder gespeicherte Artikel für alle ganz vorgelesen: Sperrbildschirm, AirPods, auch offline. |
| Français | Semaine de l'écoute | Vos articles enregistrés, lus en entier | Pendant une semaine, chaque article enregistré est lu en entier pour tous : écran verrouillé, AirPods, même hors ligne. |
| Español | Semana de escucha | Tus artículos guardados, leídos enteros | Durante una semana, cada artículo guardado se lee entero para todos: pantalla bloqueada, AirPods, incluso sin conexión. |

Every claim matches what E1 opens for the week: whole articles, the Lock Screen and AirPods
(background play), for everyone. "Offline" holds because Listen uses the device's own voices
on the saved copy. If E1 ends up opening only whole articles, drop "from the Lock Screen, with
AirPods" from the long descriptions. Each line
should get the same native-speaker check as the rest of 1.2's text.

## 4. Fallback: without Listen Week

If E1 isn't built, the event can only present the launch itself. Apple may still accept it
with the Major Update badge, but it's the weaker case (§1). Same settings, except In-App
Purchase required: **Yes** (whole articles need Pro; the first two minutes don't).

| Event name | Short description | Long description |
|---|---|---|
| Hear Your Reading List | Saved articles, read aloud by your device | New in this update: any saved article read aloud with your device's own voices, from the Lock Screen or AirPods. |

Translate it only if it's the one used.

## 5. Media

| Media | Spec (Apple) | What it shows |
|---|---|---|
| Event card image (required) | 16:9, JPEG or PNG, 1920×1080 to 3840×2160 | The Reader with the sentence being read marked, and the mini player below it |
| Event details page image (required) | 9:16, JPEG or PNG, 1080×1920 to 2160×3840 | The Lock Screen's Now Playing with an article's title and the Laterwise artwork |
| Card and details videos (optional) | Same sizes, 30 or 60 fps, MOV, M4V or MP4; they autoplay and loop | The Reader following the voice sentence by sentence, about 6 seconds, looping cleanly |

Apple's media rules: no text or logos where avoidable, above all not the event or app name; no
borders or gradients (Apple adds its own crop and gradient); the card and the details page
should look like one set; only material we made. So: no captions on these, unlike the
screenshots. They can only be captured once Listen works on a TestFlight build; the same
article (one of the Laterwise blog posts) on both keeps them consistent.

## 6. Jobs this adds to 1.2

| ID | Job | Size |
|---|---|---|
| E1 | Listen Week: all of Listen open to everyone (whole articles, background play, Lock Screen and AirPods controls, Listen to Later, sleep timer; not exports) between two dates fixed in the build (event start and end, in UTC with a day's margin either side, since regions start up to 48 hours apart); after the end, the normal paywall moment | XS |
| E2 | Deep link `nextmark://listen`: opens Later and offers Listen to Later; ignored if Later is empty | XS |
| E3 | Capture the event media from a TestFlight build | S |
