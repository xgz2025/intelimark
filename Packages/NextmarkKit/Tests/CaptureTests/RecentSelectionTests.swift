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

struct RecentSelectionTests {
    let file = FileManager.default.temporaryDirectory.appending(path: "RecentSelection-\(UUID().uuidString)/recent-selection.json")
    let pageFile = FileManager.default.temporaryDirectory.appending(path: "RecentSelection-\(UUID().uuidString)/recent-page.json")
    let page = URL(string: "https://example.com/essay")!
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func noted(_ exact: String, at time: Date? = nil) throws {
        try RecentSelection(
            url: page, title: "An Essay", quote: TextQuote(exact: exact, prefix: "Before", suffix: "after"),
            selectedAt: time ?? now
        ).write(to: file)
    }

    /// Safari shares the words with its own line breaks and spaces. Shared again (the
    /// share sheet cancelled the first time), they find their page again.
    @Test func theSameWordsFindTheirPageEachTimeTheyAreShared() throws {
        try noted("Attachment is a lasting\nbond between people.")
        let found = RecentSelection.find(matching: "Attachment is a lasting bond between people. ", from: file, pageFile: pageFile, now: now.addingTimeInterval(20))
        #expect(found?.url == page)
        #expect(found?.quote.prefix == "Before")
        let again = RecentSelection.find(matching: "Attachment is a lasting bond between people.", from: file, pageFile: pageFile, now: now.addingTimeInterval(40))
        #expect(again == found)
        #expect(RecentSelection.selected(onPage: page, from: file, now: now.addingTimeInterval(40)) == found)
    }

    @Test func chineseWordsMatchWhateverTheirLineBreaks() throws {
        try noted("依恋是一种\n持久的情感联结")
        #expect(RecentSelection.find(matching: "依恋是一种持久的情感联结", from: file, pageFile: pageFile, now: now) != nil)
    }

    /// A list across a page's section: Safari's words and the page's differ a little.
    @Test func aSectionWithListsMatchesByItsStartAndEnd() throws {
        try noted("Features\nUnified memory for arrays shared by the CPU and GPU.\nLazy computation of graphs.")
        let shared = "Features[edit]\n• Unified memory for arrays shared by the CPU and GPU.\n• Lazy computation of graphs."
        #expect(RecentSelection.find(matching: shared, from: file, pageFile: pageFile, now: now) != nil)
    }

    @Test func otherWordsOrAnOldSelectionFindNothing() throws {
        try noted("Attachment is a lasting bond between people.")
        #expect(RecentSelection.find(matching: "Something else entirely", from: file, pageFile: pageFile, now: now) == nil)
        #expect(RecentSelection.find(matching: "Attachment", from: file, pageFile: pageFile, now: now) == nil)
        #expect(RecentSelection.find(matching: "Attachment is a lasting bond between people.", from: file, pageFile: pageFile, now: now.addingTimeInterval(3600)) == nil)
    }

    /// Safari's Share button on the Mac shares the page alone: the words still selected
    /// on it make it a highlight; once deselected, or the page loaded again, they don't,
    /// though the words shared alone still find their page.
    @Test func thePageSharedAloneTakesTheWordsStillSelectedOnIt() throws {
        try noted("Attachment is a lasting bond between people.")
        let later = now.addingTimeInterval(20)
        let found = try #require(RecentSelection.selected(onPage: URL(string: "https://example.com/essay#top")!, from: file, now: later))
        #expect(found.quote.exact == "Attachment is a lasting bond between people.")
        #expect(RecentSelection.selected(onPage: URL(string: "https://example.com/other")!, from: file, now: later) == nil)

        var content = SharedContent(url: page)
        content.attachSelection(found)
        #expect(content.selection?.exact == "Attachment is a lasting bond between people.")
        #expect(content.title == "An Essay")

        RecentSelection.clear(onPage: page, from: file, now: later)
        #expect(RecentSelection.selected(onPage: page, from: file, now: later) == nil)
        #expect(RecentSelection.find(matching: "Attachment is a lasting bond between people.", from: file, pageFile: pageFile, now: later) != nil)
    }

    @Test func aPageWithWordsOfItsOwnIsNotGivenTheSelection() {
        let recent = RecentSelection(url: page, title: "An Essay", quote: TextQuote(exact: "Attachment"))
        var other = SharedContent(url: URL(string: "https://example.com/other")!)
        other.attachSelection(recent)
        #expect(other.selection == nil)
        var quoted = SharedContent(url: page, text: "Something else")
        quoted.attachSelection(recent)
        #expect(quoted.selection == nil)
    }

    @Test func sharedWordsBecomeAHighlightOnThePage() {
        var content = SharedContent(text: "Attachment is a lasting bond")
        let recent = RecentSelection(url: page, title: "An Essay", quote: TextQuote(exact: "Attachment is a lasting bond", prefix: "Before"))
        content.attachPage(from: recent)
        #expect(content.url == page)
        #expect(content.title == "An Essay")
        #expect(content.selection?.prefix == "Before")
        #expect(content.text == nil)

        var linked = SharedContent(url: URL(string: "https://other.example"), text: "Attachment is a lasting bond")
        linked.attachPage(from: recent)
        #expect(linked.url == URL(string: "https://other.example"))
    }

    /// Words selected on one page, then another site's page shown in the same tab: words
    /// shared now are that page's, and never become a highlight on the page before, even
    /// when they match what was noted there (dev.to, then a Medium story).
    @Test func wordsAreNotPutOnAPageLeftForAnotherSite() throws {
        try noted("Attachment is a lasting bond between people.")
        let words = "Attachment is a lasting bond between people."
        // The same site's next page (its address changed as it was read): still found.
        try RecentPage(url: URL(string: "https://www.example.com/essay?page=2")!, title: "An Essay", summary: nil, shownAt: now.addingTimeInterval(5))
            .write(to: pageFile)
        #expect(RecentSelection.find(matching: words, from: file, pageFile: pageFile, now: now.addingTimeInterval(10))?.url == page)
        // Another site shown after the words were selected: not that page's words.
        try RecentPage(url: URL(string: "https://someone.medium.com/a-story")!, title: "A Story", summary: nil, shownAt: now.addingTimeInterval(20))
            .write(to: pageFile)
        #expect(RecentSelection.find(matching: words, from: file, pageFile: pageFile, now: now.addingTimeInterval(30)) == nil)
        // Selected again there after it was shown: found, on that page.
        try RecentSelection(
            url: URL(string: "https://someone.medium.com/a-story")!, title: "A Story", quote: TextQuote(exact: words),
            selectedAt: now.addingTimeInterval(25)
        ).write(to: file)
        #expect(RecentSelection.find(matching: words, from: file, pageFile: pageFile, now: now.addingTimeInterval(30))?.url.host() == "someone.medium.com")
    }
}
