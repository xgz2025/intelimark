//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Foundation
import Testing
import Model
@testable import Capture

struct RecentTabTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "RecentTab-\(UUID().uuidString)")
    let page = URL(string: "https://arxiv.org/html/2612.13660v1")!
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// Safari shares a page with no link and nothing of it (its share script didn't run
    /// in time on a tab just opened): the tab in front is saved, by its link and title.
    @Test func aPageSharedAsNothingIsTheTabInFront() throws {
        let file = folder.appending(path: "recent-tab.json")
        try RecentTab(url: page, title: "A Paper", shownAt: now).write(to: file)
        var content = SharedContent()
        content.safariGaveNoLink = true
        content.useTab(RecentTab.take(from: file, now: now.addingTimeInterval(10)))
        #expect(content.url == page)
        #expect(content.title == "A Paper")
        #expect(content.sourceApp == "com.apple.Safari")
    }

    /// Its title alone, as Safari may share it: the same page.
    @Test func aPageSharedAsItsTitleAloneIsTheTabInFront() throws {
        let file = folder.appending(path: "recent-tab.json")
        try RecentTab(url: page, title: "A  Paper", shownAt: now).write(to: file)
        var content = SharedContent()
        content.safariGaveNoLink = true
        content.text = "A Paper"
        content.useTab(RecentTab.take(from: file, now: now))
        #expect(content.url == page)
        #expect(content.text == nil)
    }

    /// Words that aren't its title (text selected on it, another app's) aren't put on the
    /// tab here; nor is anything another app shared, nor a note hours old.
    @Test func otherWordsOtherAppsAndOldNotesAreNotTheTab() throws {
        let file = folder.appending(path: "recent-tab.json")
        try RecentTab(url: page, title: "A Paper", shownAt: now).write(to: file)

        var words = SharedContent()
        words.safariGaveNoLink = true
        words.text = "Some words selected on another page entirely"
        words.useTab(RecentTab.take(from: file, now: now))
        #expect(words.url == nil)

        var otherApp = SharedContent()
        otherApp.useTab(RecentTab.take(from: file, now: now))
        #expect(otherApp.url == nil)

        #expect(RecentTab.take(from: file, now: now.addingTimeInterval(4 * 3600)) == nil)
        RecentTab.clear(at: file)
        #expect(RecentTab.take(from: file, now: now) == nil)
    }
}
