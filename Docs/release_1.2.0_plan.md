# Laterwise 1.2.0: release plan

Written Dec 18, 2026. This is the plan for the whole release: scope, dates, store work and
risks. The design of each feature is in `release_1.2.0_listen_export.md`, the launch event in
`in_app_event_1.2.md`, and the featuring nomination in `featuring_nominations.md`. §7 is a
prompt to start the 1.2.0 work in a new session.

## 1. Where things stand

- **1.1.0** (build 15) is approved and live on iOS; the Mac build was in review on Dec 18.
- **1.1.1** (build 16): the arXiv list fixes ("1. 1.", and bullets on their own line),
  search through the whole of each saved article (Later's search too), and the
  French and German price-tracking keywords. Submit it soon; it needs no new screenshots.
  Once it's approved, assign the new French and German keywords to the Price tracker and
  Compare prices custom pages (`app_store_pages_1.1.0.md` §11.1).
- **1.1.0 is not nominated for featuring;** 1.2.0 is (§4).

## 2. Scope: Listen and Export with highlights

1.2 ships two features, both planned in detail in `release_1.2.0_listen_export.md`:

- **Listen:** saved articles read aloud on the device, offline, on the Lock Screen and with
  AirPods; the sentence followed in the Reader; the next article starting when one ends;
  Siri and Shortcuts. Jobs L1–L7.
- **Export with highlights:** an article with its highlights and notes as Markdown, a
  Reader-styled PDF or to Notes; Export All Highlights as a folder of Markdown. Jobs X1–X4.
- **Pro, strings and tests:** P1–P3. Listen is free for the first two minutes of any
  article; whole articles, background play, Listen to Later, the sleep timer and the export
  formats beyond highlights-only Markdown are Pro.
- **Launch event:** E1–E3 (Listen Week, the `nextmark://listen` deep link, event media).

**Deferred to 1.3,** because eight weeks won't fit them next to Listen:

- the Work Recap (`prd.md`, `ai_sessions_spec.md`);
- price protection after purchase (PRD M10);
- A3, the first-page fallbacks for papers;
- charts a page draws, drawn in a hidden view (`release_1.2.0_drawn_figures.md`). This one
  is a stretch goal: take it only if Listen and Export are Built by Jan 8.

The nomination and What's New name only what's in the build.

## 3. Timeline

| When | What |
|---|---|
| Dec 19 – Jan 8 | Build in this order: L1 → L2 → L3 → L4 → L5 → L6 → L7, then X1 → X4, P1, E1, E2. One job per session or two; each ends with CI green on the branch. |
| Dec 23 – Jan 3 | App Review and Apple's editors are slow over the holidays. Submit 1.1.1 before Dec 22 or after Jan 4. |
| Jan 8–9 | TestFlight: internal group first, then a public group (its first build needs Beta App Review, about a day). |
| **Tue Jan 12** | **Submit the featuring nomination** with the public TestFlight link and a Listen recording (four weeks' lead; Apple's minimum is three). Submit on time even without the link. |
| Jan 12–25 | Device checks (`release_1.2.0_listen_export.md` §5), TestFlight feedback, P2 strings checked by native speakers, the Listen screenshot and preview, event media (E3). |
| **Tue Jan 26** | **Submit 1.2** with the In-App Event, set to manual release. Event publish start: Jan 26 (14 days before its start). |
| **Tue Feb 9** | **Release 1.2** in the morning; Listen Week starts. |
| Feb 9–16 | Listen Week: all of Listen for everyone (whole articles, background play, Listen to Later); exports stay Pro. |
| Feb 16 onward | Review the event's numbers (App Store Connect › App Analytics › In-App Events) and Listen's paywall conversions; plan 1.3. |

If the build slips, move the release and the event together before the event's publish
start, and update the nomination's publish date (a draft can be edited; a submitted
nomination keeps its type).

## 4. Featuring nomination and launch event

- **Nomination** (`featuring_nominations.md`): App Enhancements, "Laterwise 1.2 — Listen to
  what you saved", publish date Feb 9. Before submitting, fill the **[brackets]**: CarPlay
  confirmed on a device, the TestFlight link, the recording's link (host it on
  veloworkspaces.com; the screenshots repo is private).
- **In-App Event** (`in_app_event_1.2.md`): "Listen Week", Major Update badge, Feb 9–16, deep
  link `nextmark://listen`, submitted with the 1.2 build. The dates fixed in the build (E1)
  must match the event's dates, with a day's margin either side.

## 5. Store work

- **What's New** in seven languages, naming Listen and Export with highlights.
- **Screenshots:** one new Listen shot (the Lock Screen player over the Reader) for the
  default page and the Read Later custom page, in every display size already uploaded:
  iPhone medium (required) and large, iPad 13", Mac, iPhone Duo. The generators are in
  `scripts/app_store/` (`compose_1_1.py`, `check_assets.py`); copy them to `*_1_2.py` rather
  than changing the 1.1 ones.
- **Preview:** a Listen preview for the default page (English, Japanese, Chinese at least),
  opening on the Lock Screen player within the first second.
- **Keywords:** "listen", "audio", "read aloud" and their translations, if the 100 characters
  allow; keep each custom page's keywords unique to it.
- **Promotional text:** can change any time; switch it to Listen on release day.

## 6. Risks

| Risk | What to do |
|---|---|
| Listen takes longer than planned (it's two thirds of the work) | Cut L6 (Listen to Later) or L7 (Siri) before cutting device checks; drop Export's PDF (X2) before Listen. |
| Speech stops in the background on some devices | One paragraph per utterance, a watchdog, the player as the synthesizer's only owner (`release_1.2.0_listen_export.md` §1.9); test 20 minutes with the screen locked. |
| Default voices sound weak | The hint to download an enhanced voice; Personal Voice where the person has one. |
| Review over the holidays | Nothing is submitted between Dec 22 and Jan 4. |
| The event and the release dates drift apart | Change both together before Jan 26; the build's dates (E1) have a day's margin. |
| CI blocked by GitHub billing (happened twice in 1.1) | Check Settings › Billing before the busy weeks. |
| A feature named in the nomination slips | Edit the draft before submitting; name only what's Built. |

## 7. Prompt for the 1.2.0 session

Copy this into a new session on the `xgz2025/intelimark` repository:

```text
We're building Laterwise 1.2.0 (code name Nextmark). 1.1.0 is live and 1.1.1 is on main.
Read these first, in this order:
- CLAUDE.md (project rules: Swift 6 strict concurrency, warning-free build, copyright
  header on every source file, extensions never open the database or run AI, AI writes
  only the derived layer, tests never touch AppGroup locations, no model identifiers
  anywhere in the repo)
- Docs/architecture.md
- Docs/release_1.2.0_plan.md (scope, dates, store work, risks)
- Docs/release_1.2.0_listen_export.md (the design of Listen and Export, with the job table
  in §0)
- Docs/in_app_event_1.2.md (Listen Week and the nextmark://listen deep link)

Scope is Listen (L1-L7), Export with highlights (X1-X4), Pro, strings and tests (P1-P3)
and the event's code (E1, E2). Everything else in the 1.2 docs is deferred to 1.3.

Work in this order: L1, L2, L3, L4, L5, L6, L7, X1, X2, X3, X4, P1, E1, E2, then P2 and P3.
For each job:
1. Re-read its section of release_1.2.0_listen_export.md and the code it touches.
2. Build it with unit tests (Swift Testing, in Packages/NextmarkKit).
3. Push to the session's branch and wait for the GitHub Actions CI workflow (macOS
   runner; there is no Swift toolchain on Linux). Fix anything that fails.
4. Set its status to Built in §0 of release_1.2.0_listen_export.md, noting what still
   needs checking on a device.
5. Tell me what changed, what to check on a device, and ask before starting the next job.

Rules: don't open or merge a pull request unless I ask. Don't put any other company's name
in user-visible strings. All user-visible strings go in Localizable.xcstrings with all six
translations. Users see "Laterwise" (留一手 in Simplified Chinese, あとで使う in Japanese);
the code keeps the name Nextmark. Keep the build number above the last uploaded build (16
is 1.1.1); set MARKETING_VERSION to 1.2.0 in project.yml and the Safari manifest when the
first 1.2 job lands.

Target dates: Built by Jan 8, 2027; TestFlight Jan 9; featuring nomination Jan 12; submit
Jan 26 with the Listen Week event; release Feb 9.
```
