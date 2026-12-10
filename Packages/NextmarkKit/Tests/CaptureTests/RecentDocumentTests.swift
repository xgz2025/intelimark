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

struct RecentDocumentTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "RecentDocument-\(UUID().uuidString)")
    let paper = URL(string: "https://arxiv.org/pdf/2602.11106v1")!
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func pdfsAreKnownByTheirAddress() {
        #expect(RecentDocument.isDocument(paper))
        #expect(RecentDocument.isDocument(URL(string: "https://example.com/files/report.pdf")))
        #expect(RecentDocument.isDocument(URL(string: "https://openreview.net/pdf?id=abc")))
        #expect(!RecentDocument.isDocument(URL(string: "https://arxiv.org/abs/2602.11106")))
        #expect(!RecentDocument.isDocument(URL(string: "https://en.wikipedia.org/wiki/PDF")))
    }

    /// Safari shares a PDF it shows as nothing: the PDF just open, as often as it's
    /// shared (again, after its item was deleted).
    @Test func nothingSharedIsThePDFJustOpen() throws {
        let file = folder.appending(path: "recent-document.json")
        try RecentDocument(url: paper, title: "2602.11106v1.pdf", openedAt: now).write(to: file)
        var content = SharedContent()
        content.useDocument(RecentDocument.take(from: file, now: now.addingTimeInterval(60)))
        #expect(content.url == paper)
        #expect(RecentDocument.take(from: file, now: now.addingTimeInterval(120))?.url == paper)

        try RecentDocument(url: paper, title: nil, openedAt: now).write(to: file)
        #expect(RecentDocument.take(from: file, now: now.addingTimeInterval(3600))?.url == paper)
        #expect(RecentDocument.take(from: file, now: now.addingTimeInterval(4 * 3600)) == nil)
    }

    /// A page noted in front after the PDF (Safari's extension saw it shown or used): the
    /// PDF isn't on screen any more, however recently it was, so a PDF opened next on a
    /// site the extension can't see isn't saved as that one. Shown again, it's noted again.
    @Test func aPageShownAfterThePDFMeansItsNoLongerInFront() throws {
        let file = folder.appending(path: "recent-document.json")
        let pageFile = folder.appending(path: "recent-page.json")
        let tabFile = folder.appending(path: "recent-tab.json")
        try RecentDocument(url: paper, title: nil, openedAt: now).write(to: file)
        #expect(RecentDocument.inFront(from: file, pageFile: pageFile, tabFile: tabFile, now: now.addingTimeInterval(5))?.url == paper)

        try RecentPage(url: URL(string: "https://example.com/news")!, title: "News", summary: nil, shownAt: now.addingTimeInterval(30)).write(to: pageFile)
        #expect(RecentDocument.inFront(from: file, pageFile: pageFile, tabFile: tabFile, now: now.addingTimeInterval(60)) == nil)

        try RecentDocument(url: paper, title: nil, openedAt: now.addingTimeInterval(90)).write(to: file)
        #expect(RecentDocument.inFront(from: file, pageFile: pageFile, tabFile: tabFile, now: now.addingTimeInterval(120))?.url == paper)
    }

    /// A page opened in a new tab after the PDF, noted by the extension as the tab in
    /// front before the page itself has run anything (arXiv's HTML paper after its PDF):
    /// the PDF isn't what Safari shares now. A note of the PDF's own tab, or of the PDF
    /// shown as a page, keeps it in front.
    @Test func aTabNotedInFrontAfterThePDFMeansItsNoLongerInFront() throws {
        let file = folder.appending(path: "recent-document.json")
        let pageFile = folder.appending(path: "recent-page.json")
        let tabFile = folder.appending(path: "recent-tab.json")
        try RecentDocument(url: paper, title: nil, openedAt: now).write(to: file)
        try RecentTab(url: paper, title: nil, shownAt: now).write(to: tabFile)
        try RecentPage(url: paper, title: nil, summary: nil, shownAt: now.addingTimeInterval(2)).write(to: pageFile)
        #expect(RecentDocument.inFront(from: file, pageFile: pageFile, tabFile: tabFile, now: now.addingTimeInterval(5))?.url == paper)

        let html = URL(string: "https://arxiv.org/html/2612.13660v1")!
        try RecentTab(url: html, title: "A Paper", shownAt: now.addingTimeInterval(30)).write(to: tabFile)
        #expect(RecentDocument.inFront(from: file, pageFile: pageFile, tabFile: tabFile, now: now.addingTimeInterval(31)) == nil)

        // Safari shares the page as nothing: the tab in front is saved, not the PDF.
        var content = SharedContent()
        content.safariGaveNoLink = true
        content.useDocument(RecentDocument.inFront(from: file, pageFile: pageFile, tabFile: tabFile, now: now.addingTimeInterval(31)))
        content.useTab(RecentTab.take(from: tabFile, now: now.addingTimeInterval(31)))
        #expect(content.url == html)
        #expect(content.title == "A Paper")
    }

    /// Another page in front in Safari: the PDF before is forgotten, so a PDF opened
    /// next, which Safari also shares as nothing, isn't saved as that one.
    @Test func anotherPageInFrontForgetsThePDF() throws {
        let file = folder.appending(path: "recent-document.json")
        try RecentDocument(url: paper, title: nil, openedAt: now).write(to: file)
        RecentDocument.clear(at: file)
        #expect(RecentDocument.take(from: file, now: now) == nil)

        var content = SharedContent()
        content.useDocument(RecentDocument.take(from: file, now: now))
        #expect(content.url == nil)
    }

    /// The next PDF's link replaces the one before; a copy of a PDF an earlier version kept
    /// beside it goes.
    @Test func theNextPDFsLinkReplacesTheOneBefore() throws {
        let file = folder.appending(path: "recent-document.json")
        let ticket = URL(string: "https://keyflight.io/tickets/2026-10-27-rmPWYm9Nt.pdf")!
        try RecentDocument(url: paper, title: nil, openedAt: now).write(to: file)
        let former = RecentDocument.formerCopy(beside: file)
        try Data("%PDF-1.7".utf8).write(to: former)
        try RecentDocument(url: ticket, title: nil, openedAt: now).write(to: file)
        #expect(RecentDocument.take(from: file, now: now)?.url == ticket)
        #expect(!FileManager.default.fileExists(atPath: former.path(percentEncoded: false)))
    }

    @Test func aPDFFileGetsItsLinkOnlyWhenItsNameIsThatOne() {
        let recent = RecentDocument(url: paper, title: nil)
        var same = SharedContent(files: [PayloadFile(fileName: "0-2602.11106v1.pdf", contentType: "com.adobe.pdf")])
        same.useDocument(recent)
        #expect(same.url == paper)

        var other = SharedContent(files: [PayloadFile(fileName: "0-Q3 report.pdf", contentType: "com.adobe.pdf")])
        other.useDocument(recent)
        #expect(other.url == nil)

        var words = SharedContent(text: "a thought")
        words.useDocument(recent)
        #expect(words.url == nil)
    }

    /// Safari on iPad may share its Start Page, drawn as a PDF, for the PDF it shows.
    @Test func safarisStartPageDrawnAsAPDFIsThePDFJustOpen() {
        let ticket = URL(string: "https://keyflight.io/tickets/2026-10-23-bzmQ2PCgl.pdf")!
        let startPage = PayloadFile(fileName: "0-Start Page.pdf", contentType: "com.adobe.pdf")
        var content = SharedContent(title: "Start Page", files: [startPage])
        content.dropStartPageTitle()
        let dropped = content.useDocument(RecentDocument(url: ticket, title: nil))
        #expect(dropped == startPage)
        #expect(content.files.isEmpty)
        #expect(content.url == ticket)
        #expect(content.title == nil)

        // Without a PDF just open, what came is kept.
        var alone = SharedContent(files: [startPage])
        #expect(alone.useDocument(nil) == nil)
        #expect(alone.files == [startPage])

        var chinese = SharedContent(files: [PayloadFile(fileName: "0-起始页.pdf", contentType: "com.adobe.pdf")])
        #expect(chinese.useDocument(RecentDocument(url: ticket, title: nil)) != nil)
        #expect(chinese.url == ticket)
    }

    @Test func safarisStartPageIsNoTitle() {
        var content = SharedContent(url: paper, title: "Start Page")
        content.dropStartPageTitle()
        #expect(content.title == nil)
        var chinese = SharedContent(url: paper, title: "起始页")
        chinese.dropStartPageTitle()
        #expect(chinese.title == nil)
        var page = SharedContent(url: paper, title: "Scaling Laws")
        page.dropStartPageTitle()
        #expect(page.title == "Scaling Laws")
    }

    @Test func anArXivFileNameIsItsPDF() {
        var content = SharedContent(title: "2602.11106v2.pdf")
        content.useArXivName()
        #expect(content.url == URL(string: "https://arxiv.org/pdf/2602.11106v2"))

        var other = SharedContent(title: "Holiday plans")
        other.useArXivName()
        #expect(other.url == nil)
    }

    @Test func theSafariExtensionIsKnownToHaveRun() {
        let marker = folder.appending(path: "safari-extension-used")
        #expect(!SafariExtensionUse.hasBeenUsed(at: marker))
        SafariExtensionUse.markUsed(at: marker)
        #expect(SafariExtensionUse.hasBeenUsed(at: marker))
    }

    /// The Mac's App Group folder is in "Group Containers": a space in its path.
    @Test func theSafariExtensionIsKnownToHaveRunWhereThePathHasASpace() throws {
        let marker = folder.appending(path: "Group Containers/safari-extension-used")
        #expect(!SafariExtensionUse.hasBeenUsed(at: marker))
        SafariExtensionUse.markUsed(at: marker)
        #expect(SafariExtensionUse.hasBeenUsed(at: marker))
        let file = folder.appending(path: "Group Containers/recent-document.json")
        try RecentDocument(url: paper, title: "A Paper", openedAt: now).write(to: file)
        #expect(RecentDocument.take(from: file, now: now)?.url == paper)
    }
}
