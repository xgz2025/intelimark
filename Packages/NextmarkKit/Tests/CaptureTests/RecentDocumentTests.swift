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
        #expect(RecentDocument.take(from: file, now: now.addingTimeInterval(3600)) == nil)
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
}
