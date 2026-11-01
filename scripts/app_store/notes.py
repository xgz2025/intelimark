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
# Notes for App Review (App Store Connect › App Review Information › Notes, 4,000
# characters at most), one for the iOS app and one for the Mac app.

COMMON_TOP = """No sign-in is needed: Laterwise has no account and no server of its own.

ABOUT THE APP
Laterwise saves web pages, highlights, PDFs, tickets and products from the Share sheet, and brings them back at the right moment (reminders before a trip, a price that drops, a highlight opened at its place).
Who it's for: anyone who saves things to act on later: shoppers comparing a product's price across shops, travellers keeping tickets and itineraries, and students and professionals saving articles, papers and highlights to read.

NO SERVER, NO CHINA ICP FILING NEEDED
Everything a user saves stays on their device and syncs only through their own iCloud (CloudKit private database). The app connects only to the web pages the user saves, to read their title, price and picture, and to Apple's services (iCloud, StoreKit, Apple Maps). It runs no server and provides no internet information service of its own, so it doesn't require an ICP filing for distribution in mainland China. No data is collected (privacy label: Data Not Collected). Understanding runs on the device, with Apple Intelligence where available; the app works fully without it."""

IOS_SETUP = """SETUP FOR HIGHLIGHTS (iPhone and iPad only)
Safari shares selected text without its page link. To let Laterwise keep the page, turn on its Safari extension once: Settings › Apps › Safari › Extensions › Laterwise › on, and set it to Allow on all websites.

PERMISSIONS (each asked only when its feature is first used, all optional)
Notifications: reminders. Photos: Screenshot Rescue. Camera: price tags and book pages. Location: nearby shops for a price tag, only while the app is open."""

MAC_SETUP = """SETUP FOR HIGHLIGHTS
Safari's Share (right-click › Share, or the Share button) shares selected text without its page, and a page without its selection. To save a highlight with its page, turn on Laterwise's Safari extension once: Safari › Settings › Extensions › Laterwise › on, and allow it on all websites. It also adds the Laterwise button to Safari's toolbar. Quick Capture: press ⌥⌘S in any app.

PERMISSIONS (each asked only when its feature is first used, all optional)
Notifications: reminders."""

def cases(platform):
    share = "Share › Laterwise" if platform == "ios" else "the Share button › Laterwise"
    select = ("select a paragraph, tap Share in the edit menu, choose Laterwise, then Save"
              if platform == "ios" else
              "select a paragraph, Control-click it, choose Share › Laterwise, then Save")
    tap = "Tap" if platform == "ios" else "Click"
    return f"""TEST CASES (a screen recording of each is attached)
1. Save a highlight and open it at its place
In Safari open https://machinelearning.apple.com/research/mlx-distributed-inference, {select}. In Laterwise, open the item in Later and {tap.lower()} Open at Highlight: Safari opens the page scrolled to the highlighted text. Save a second paragraph of the same page the same way: it joins the same item, which then shows both highlights (Free keeps 3 per page together; a 4th is saved on its own and Pro is offered).

2. Save a paper (PDF)
In Safari open https://arxiv.org/pdf/2602.11106, then {share} › Save. In Later, the item shows the paper's title, authors and abstract.

3. Save an airline ticket
In Safari open https://keyflight.io/tickets/2026-10-27-rmPWYm9Nt.pdf, then {share} › Save. The item is titled by its destination (Munich): flight UA 8870, New York (JFK) to Munich (MUC), departing Nov 17, 2026, with reminders 1 day and 3 hours before. (Once the flight has passed, the trip moves to Done on its own.)

4. Save a product and compare prices
In Safari open https://www.apple.com/shop/buy-watch/apple-watch-ultra, then {share} › Save. The item shows the watch's name, price and picture. Save the same watch from a second shop (for example its page on amazon.com or bestbuy.com): Laterwise groups the two, and comparing their prices side by side is a Pro feature, so the paywall appears.

5. In-App Purchases
Settings › Laterwise Pro › Upgrade to Pro opens the paywall: Monthly, Yearly (with a 14-day free trial) and Lifetime. Restore Purchases is on the same screen. Free keeps unlimited saving, search and sync; Pro adds Auto Price Watch, price comparison, any number of highlights per page with colors (marked and shown again on the page by the Safari extension), Moments reminders, Briefs and unlimited smart groups."""

IOS_EXTRA = """

6. Save a copied link
Copy any web link, open Laterwise: Later shows "Copied a link?" with the system Paste button. {tap} it to save the link."""

MAC_EXTRA = """

6. Save a PDF from Finder and find it by its words
In Finder, Control-click any PDF › Share › Laterwise › Save. In Laterwise, search for a word from inside the PDF: the item is found by its content. Open it to see the PDF again."""

CONTACT = """CONTACT
laterwise@veloworkspaces.com"""

def notes(platform):
    parts = [COMMON_TOP, IOS_SETUP if platform == "ios" else MAC_SETUP, cases(platform)]
    if platform == "ios":
        parts[-1] += IOS_EXTRA.replace("{tap}", "Tap")
    else:
        parts[-1] += MAC_EXTRA
    parts.append(CONTACT)
    return "\n\n".join(parts)

if __name__ == "__main__":
    for p in ("ios", "mac"):
        n = notes(p)
        print(p, len(n))
        assert len(n) <= 4000
