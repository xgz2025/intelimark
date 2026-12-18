# Featuring nomination: 1.2.0

Draft for App Store Connect › Featuring Nominations, written Dec 16, 2026 and reviewed
Dec 18. Each field follows the form's order: name, type, description, publish date, then the
additional information. Apple sets no character limits on these fields; the description is
kept to what an editor can take in at one reading.

Apple's guidance, from its help page: submit "as early as possible, with a minimum lead time
of 3 weeks"; state the purpose and the priority of the nomination; describe the update and
what the new features are for. Up to 5 supplemental links are allowed, TestFlight public
links included. After submitting, the type and related apps can't be changed; a draft can.

**1.1.0 is not nominated.** It was approved within hours of submission, before a nomination's
3-week lead time could run; the effort goes into 1.2.0.

Facts to confirm before submitting are in **[brackets]**.

## 1. Laterwise 1.2.0

**Submit:** on Jan 12, 2027, with the public TestFlight link and a Listen recording, for a
release on Feb 9 (four weeks, inside Apple's three-week minimum). Save the draft now; the
plan and dates are in `release_1.2.0_plan.md`. If Listen isn't on TestFlight by Jan 12,
submit anyway without the link rather than late: lead time matters more than the link.

**Name only what will ship.** 1.2's plans hold more (the Work Recap, price protection after
purchase, charts a page draws), and eight weeks won't fit all of it. The nomination leads
with Listen and Export with highlights, the two planned in `release_1.2.0_listen_export.md`;
add others to the description only once they're in the build. A nomination that describes
features that then slip hurts more than a short one.

| Field | Entry |
|---|---|
| Nomination name | Laterwise 1.2 — Listen to what you saved |
| Type | App Enhancements |
| Publish date | Feb 9, 2027 [the planned release day; move it if the release moves] |
| Related apps | Laterwise |
| Platforms | iOS (iPhone, iPad), macOS |
| Countries or regions | All where the app is available |
| Localizations | All seven |
| In-App Events | Recommended: the "Listen Week" event (`in_app_event_1.2.md`), attached here once it exists. Events show on the product page and in search, featured or not. |

**Description**

> Laterwise 1.2 lets people listen to the articles they saved.
>
> Listen reads any saved article aloud in a natural voice of its language, entirely on the
> device: no text leaves the iPhone, it works offline, and it keeps going on the Lock Screen,
> with the screen off, and with AirPods and car controls [confirm CarPlay in device checks]. In the Reader, the sentence
> being read is marked and followed; tap a paragraph to start there. When an article ends,
> the next one in the reading list begins, so a commute or a walk works through the list
> hands-free. Siri and Shortcuts can start and resume listening.
>
> Formulas, figures, tables and code are handled for the ear: captions are read, symbols
> spoken properly, and what can't be said is announced rather than garbled.
>
> Export with highlights sends an article with its highlights and notes to Markdown, a PDF
> styled like the Reader with highlights in their colours, or Notes; and exports every
> highlight in the library at once as a folder of Markdown files, ready for Obsidian-style
> notes.
>
> Anyone can listen to the first two minutes of any article; whole articles, background play
> and the export formats are part of Laterwise Pro. In launch week, Listen Week lets everyone
> listen to whole articles.
>
> Like the rest of Laterwise, it needs no account, collects no data, and runs on the device
> with the system's speech voices, AVFoundation, Now Playing and App Intents, on iPhone,
> iPad and Mac, in seven languages.
>
> Priority: high. Listen makes saved reading usable away from the screen, which also opens
> the app to people for whom reading on screen is hard.

**Supplemental materials**

1. TestFlight public link [create a public beta group for 1.2; external testing needs Beta
   App Review, usually a day]
2. A 30-second recording of Listen with the Lock Screen and the Reader following along,
   at a public link [record from the TestFlight build; host it on veloworkspaces.com, since
   the screenshots repo is private]
3. The App Store page
4. A blog post or short note on Listen [optional, on the website]
5. Privacy policy

**Helpful details**

> Accessibility: Listen is built for people with low vision, dyslexia or reading fatigue as
> much as for commuters: it uses the best voice installed for each language (Premium, then
> Enhanced), offers Personal Voice where the person has made one, plays at 0.75× to 2×, and
> its controls are all reachable from the Lock Screen, AirPods and Siri.
>
> Inclusivity: voices follow each article's language, so a Japanese article is read in
> Japanese and an English one in English, in the same list.
>
> About us: [independent developer, Veloworkspaces; one sentence on who builds Laterwise and why].

## 2. What raises the odds

- **A working TestFlight build** linked in the nomination: editors can try it, which a
  description can't replace.
- **Ratings:** none are required, but a page with a handful of good ratings reads as
  trustworthy. Check the count in App Store Connect before submitting; 1.1.0's review prompt
  should have brought some by January.
- **Honest about Pro:** the description says what's free and what's Pro, so an editor
  trying the build isn't surprised by the paywall.
- **A public preview link** for each nomination, since the screenshots repo is private.
- **Apple's latest technology, used for real:** iPhone Duo layouts, widgets, App Intents
  and on-device Apple Intelligence are all genuine in Laterwise; list only what's in the
  build.
- **Nominate every release** with something worth telling, not just the big ones; a
  nomination is never held against later ones.
