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
import GRDB
import Model
import Capture
@testable import Library

/// Several highlights on one page are one item (Docs/highlights.md).
struct HighlightTests {
    let database: LibraryDatabase
    let store: EnvelopeStore
    let ingestor: Ingestor
    let repository: ItemRepository
    let page = URL(string: "https://www.example.com/essay")!
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "HighlightTests-\(UUID().uuidString)")
        database = try LibraryDatabase.inMemory()
        store = EnvelopeStore(inboxURL: root.appending(path: "Inbox"))
        ingestor = Ingestor(store: store, database: database, itemsDirectory: root.appending(path: "Items"))
        repository = ItemRepository(database: database)
    }

    func highlight(
        _ words: String, on url: URL? = nil, at seconds: TimeInterval = 0, note: String? = nil, intent: Intent? = nil
    ) -> CaptureEnvelope {
        CaptureEnvelope(
            id: ULID(), capturedAt: start.addingTimeInterval(seconds), device: "d", surface: .safariExtension,
            url: url ?? page, title: "An Essay", selection: TextQuote(exact: words), userIntent: intent, userNote: note
        )
    }

    @discardableResult
    func save(_ envelope: CaptureEnvelope, keepsAll: Bool = false, at seconds: TimeInterval = 0) async throws -> IngestReport {
        try store.commit(envelope)
        return try await ingestor.ingestPendingReportingFailures(now: start.addingTimeInterval(seconds), keepsAllHighlights: keepsAll)
    }

    @Test func aHighlightSavedIsTheItemsFirst() async throws {
        let first = highlight("The first passage.", note: "why I saved it")
        try await save(first)
        let highlights = try await repository.highlights(forItem: first.id.rawValue)
        #expect(highlights.map(\.id) == [first.id.rawValue])
        #expect(highlights.first?.quote == "The first passage.")
        // The note typed is the item's, not said twice.
        #expect(highlights.first?.note == nil)
        #expect(try await repository.item(id: first.id.rawValue)?.note == "why I saved it")
    }

    @Test func moreHighlightsOnThePageJoinItsItem() async throws {
        let first = highlight("The first passage.")
        try await save(first)
        try await repository.setStatus(.done, forItem: first.id.rawValue, now: start.addingTimeInterval(10))

        let second = highlight("A second passage.", on: URL(string: "https://example.com/essay#section-2"), at: 60, note: "good point", intent: .reference)
        let report = try await save(second, at: 60)
        #expect(report.ingested == [first.id.rawValue])
        #expect(report.addedHighlights == [AddedHighlight(itemID: first.id.rawValue, title: "An Essay", count: 2)])
        #expect(try await repository.item(id: second.id.rawValue) == nil)

        let highlights = try await repository.highlights(forItem: first.id.rawValue)
        #expect(highlights.map(\.quote) == ["The first passage.", "A second passage."])
        #expect(highlights.last?.id == second.id.rawValue)
        #expect(highlights.last?.note == "good point")
        let item = try #require(try await repository.item(id: first.id.rawValue))
        #expect(item.status == .inbox)
        #expect(item.intent == .reference)
        #expect(item.resurfacedAt == start.addingTimeInterval(60))
        // The item's own words and anchor stay as they were saved.
        #expect(item.text == "The first passage.")
    }

    /// A highlight marked on an article saved without a copy brings the page as Safari
    /// shows it: the copy is made from it (Docs/release_1.1.0.md §5.13).
    @Test func aHighlightOnAnArticleWithoutACopyBringsItsPage() async throws {
        let saved = CaptureEnvelope(id: ULID(), capturedAt: start, device: "d", surface: .shareSheet, url: page, title: "An Essay")
        try await save(saved)
        let itemID = saved.id.rawValue
        // Its page read (Extract done), but no copy made.
        _ = try await database.writer.write { db in try JobRecord.deleteAll(db) }

        let marked = highlight("A passage marked later.", at: 60)
        let pageDirectory = try store.makePayloadDirectory(for: marked.id)
        try Data("<html><body><p>The essay as shown.</p></body></html>".utf8).write(to: pageDirectory.appending(path: ReadingCopy.sourcePageName))
        let report = try await save(marked, at: 60)
        #expect(report.addedHighlights.map(\.itemID) == [itemID])

        let kept = ingestor.itemsDirectory.appending(path: itemID).appending(path: ReadingCopy.sourcePageName)
        #expect(FileManager.default.fileExists(atPath: kept.path(percentEncoded: false)))
        let jobs = try await database.writer.read { db in try JobRecord.filter(Column("itemID") == itemID).fetchAll(db) }
        #expect(jobs.filter { $0.stage == .readingCopy }.count == 1)
    }

    /// A saved page sent again with charts it drew after it was saved (G50): its copy is
    /// made again from it, and nothing else happens to the item. A page as drawn as the
    /// copy's is let go, and one never saved adds nothing.
    @Test func aPageUpdateRemakesOnlyItsCopy() async throws {
        let saved = CaptureEnvelope(id: ULID(), capturedAt: start, device: "d", surface: .shareSheet, url: page, title: "An Essay")
        try await save(saved)
        let itemID = saved.id.rawValue
        _ = try await database.writer.write { db in try JobRecord.deleteAll(db) }
        let before = try #require(try await repository.item(id: itemID))
        // Its copy, made from Safari's page before the charts were drawn.
        let itemDirectory = ingestor.itemsDirectory.appending(path: itemID)
        let reader = ReadingCopy.directory(inItemDirectory: itemDirectory)
        try FileManager.default.createDirectory(at: reader, withIntermediateDirectories: true)
        try Data("<p>The essay.</p>".utf8).write(to: reader.appending(path: ReadingCopy.documentName))
        let first = ReadingCopy(sourceURL: page, madeAt: start, wordCount: 2, imageCount: 0, byteSize: 16, fromSafari: true, drawingCount: 0)
        try first.encoded().write(to: reader.appending(path: ReadingCopy.infoName))
        let kept = itemDirectory.appending(path: ReadingCopy.sourcePageName)

        func update(drawings: Int, on url: URL, at seconds: TimeInterval) async throws -> IngestReport {
            let envelope = CaptureEnvelope(id: ULID(), capturedAt: start.addingTimeInterval(seconds), device: "d", surface: .safariExtension, url: url, title: "An Essay")
            var flagged = envelope
            flagged.pageUpdate = true
            let directory = try store.makePayloadDirectory(for: flagged.id)
            let charts = String(repeating: "<figure><img src=\"data:image/png;base64,AA==\" data-laterwise-drawing=\"\"></figure>", count: drawings)
            try Data("<html><body><p>The essay.</p>\(charts)</body></html>".utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName))
            return try await save(flagged, at: seconds)
        }

        // Two charts drawn since: the page is kept for a new copy.
        let report = try await update(drawings: 2, on: page, at: 60)
        #expect(report.ingested.isEmpty && report.notices.isEmpty)
        #expect(FileManager.default.fileExists(atPath: kept.path(percentEncoded: false)))
        let jobs = try await database.writer.read { db in try JobRecord.filter(Column("itemID") == itemID).fetchAll(db) }
        #expect(jobs.map(\.stage) == [.readingCopy])
        let after = try #require(try await repository.item(id: itemID))
        #expect(after.status == before.status && after.resurfacedAt == before.resurfacedAt)
        #expect(try store.committedCaptures().isEmpty)

        // No more drawn than the copy holds: Safari's copy stays.
        try FileManager.default.removeItem(at: kept)
        var second = first
        second.drawingCount = 2
        try second.encoded().write(to: reader.appending(path: ReadingCopy.infoName))
        _ = try await update(drawings: 2, on: page, at: 120)
        #expect(!FileManager.default.fileExists(atPath: kept.path(percentEncoded: false)))

        // A page never saved: nothing is added.
        let other = URL(string: "https://www.example.com/another")!
        let none = try await update(drawings: 3, on: other, at: 180)
        #expect(none.ingested.isEmpty)
        #expect(try await repository.item(id: itemID) != nil)
        let count = try await database.writer.read { db in try ItemRecord.fetchCount(db) }
        #expect(count == 1)
        #expect(try store.committedCaptures().isEmpty)
        #expect(ReadingCopy.drawingCount(inPage: "<img data-laterwise-drawing=\"\"><img data-laterwise-drawing>") == 2)
    }

    @Test func theSameWordsAgainAreKeptOnce() async throws {
        let first = highlight("The first passage.")
        try await save(first)
        let report = try await save(highlight("The  first\npassage.", at: 30), at: 30)
        #expect(report.alreadySaved.map(\.itemID) == [first.id.rawValue])
        #expect(report.addedHighlights.isEmpty)
        #expect(try await repository.highlights(forItem: first.id.rawValue).count == 1)
        // Selected again a little differently at its ends: still that one.
        try await save(highlight("the first passage", at: 40), at: 40)
        #expect(try await repository.highlights(forItem: first.id.rawValue).count == 1)
        // Part of it, or more of the page: a highlight of its own.
        let longer = highlight("The first passage. And the next sentence after it.", at: 50)
        #expect(try await save(longer, at: 50).addedHighlights.first?.count == 2)
    }

    /// Free keeps 3 together; a 4th is saved on its own, nothing lost. Pro keeps any number.
    @Test func freeKeepsThreeHighlightsTogether() async throws {
        let first = highlight("One.")
        try await save(first)
        try await save(highlight("Two.", at: 1), at: 1)
        try await save(highlight("Three.", at: 2), at: 2)
        let fourth = highlight("Four.", at: 3)
        let report = try await save(fourth, at: 3)
        #expect(report.ingested == [fourth.id.rawValue])
        #expect(report.overHighlightLimit == [fourth.id.rawValue])
        #expect(try await repository.highlights(forItem: first.id.rawValue).count == 3)
        #expect(try await repository.highlights(forItem: fourth.id.rawValue).map(\.quote) == ["Four."])

        // With Pro, the next joins the page's first item, the one every device picks.
        let fifth = highlight("Five.", at: 4)
        let pro = try await save(fifth, keepsAll: true, at: 4)
        #expect(pro.ingested == [first.id.rawValue])
        #expect(pro.overHighlightLimit.isEmpty)
        #expect(try await repository.highlights(forItem: first.id.rawValue).count == 4)
    }

    /// A page saved first, highlighted later: the highlight joins it. Saved again
    /// without one, the page's item comes back, highlights and all.
    @Test func aSavedPageTakesItsHighlightsAndComesBack() async throws {
        let saved = CaptureEnvelope(id: ULID(), capturedAt: start, device: "d", surface: .shareSheet, url: page)
        try await save(saved)
        let report = try await save(highlight("A passage.", at: 20), at: 20)
        #expect(report.ingested == [saved.id.rawValue])
        #expect(try await repository.highlights(forItem: saved.id.rawValue).count == 1)

        let again = CaptureEnvelope(id: ULID(), capturedAt: start.addingTimeInterval(40), device: "d", surface: .shareSheet, url: page)
        let back = try await save(again, at: 40)
        #expect(back.alreadySaved.map(\.itemID) == [saved.id.rawValue])
        #expect(try await repository.item(id: saved.id.rawValue)?.resurfacedAt == start.addingTimeInterval(40))
    }

    @Test func otherPagesAndTrashedItemsAreKeptApart() async throws {
        let first = highlight("A passage.")
        try await save(first)
        let elsewhere = highlight("Another passage.", on: URL(string: "https://www.example.com/other"), at: 10)
        #expect(try await save(elsewhere, at: 10).ingested == [elsewhere.id.rawValue])

        try await repository.setStatus(.trashed, forItem: first.id.rawValue, now: start.addingTimeInterval(20))
        let after = highlight("A later passage.", at: 30)
        #expect(try await save(after, at: 30).ingested == [after.id.rawValue])
    }

    /// Later lists an item given a highlight from then: at its top.
    @Test func anItemGivenAHighlightComesToTheTopOfLater() async throws {
        let first = highlight("A passage.")
        try await save(first)
        let other = CaptureEnvelope(
            id: ULID(), capturedAt: start.addingTimeInterval(10), device: "d", surface: .shareSheet, url: URL(string: "https://example.org/news")
        )
        try await save(other, at: 10)
        #expect(try await firstValue(repository.inboxItems())?.map(\.id) == [other.id.rawValue, first.id.rawValue])
        try await save(highlight("Another passage.", at: 20), at: 20)
        #expect(try await firstValue(repository.inboxItems())?.map(\.id) == [first.id.rawValue, other.id.rawValue])
    }

    /// Items saved with a highlight before: it becomes their first, once, and syncs.
    @Test func itemsSavedBeforeGetTheirHighlight() async throws {
        let first = highlight("An older passage.")
        try await save(first)
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM highlight")
            try db.execute(sql: "DELETE FROM syncChange")
            try LibraryDatabase.backfillHighlights(db)
            try LibraryDatabase.backfillHighlights(db)
        }
        let highlights = try await repository.highlights(forItem: first.id.rawValue)
        #expect(highlights.map(\.id) == [first.id.rawValue])
        #expect(highlights.first?.textQuote?.exact == "An older passage.")
        #expect(highlights.first?.pageURL == page)
        let queued = try await database.writer.read { db in
            try String.fetchAll(db, sql: "SELECT recordName FROM syncChange WHERE recordType = 'Highlight'")
        }
        #expect(queued == [first.id.rawValue])
    }

    /// One link marks every highlight; the chosen one comes first, where Safari scrolls.
    @Test func aHighlightOpensThePageWithTheOthersMarked() async throws {
        let first = highlight("The first passage.")
        try await save(first)
        try await save(highlight("A second passage.", at: 10), at: 10)
        let highlights = try await repository.highlights(forItem: first.id.rawValue)
        let all = try #require(HighlightRecord.pageLink(for: highlights)).absoluteString
        #expect(all == "https://www.example.com/essay#:~:text=The%20first%20passage.&text=A%20second%20passage.")
        let second = try #require(highlights.last?.pageLink(with: highlights)).absoluteString
        #expect(second == "https://www.example.com/essay#:~:text=A%20second%20passage.&text=The%20first%20passage.")

        // A link too long leaves the last ones out, never the chosen one.
        let quotes = (0..<40).map { TextQuote(exact: "Passage number \($0) of many on this page.") }
        let capped = try #require(TextFragment.url(for: page, quotes: quotes, limit: 400)).absoluteString
        #expect(capped.count <= 400)
        #expect(capped.contains("text=Passage%20number%200%20"))
        #expect(!capped.contains("number%2039"))
    }

    @Test func notesColorsAndDeletingAreThePersons() async throws {
        let first = highlight("The first passage.")
        try await save(first)
        let second = highlight("A second passage.", at: 10)
        try await save(second, at: 10)
        try await repository.setNote("  keep this  ", forHighlight: second.id.rawValue)
        try await repository.setColor(.green, forHighlight: second.id.rawValue)
        var highlights = try await repository.highlights(forItem: first.id.rawValue)
        #expect(highlights.last?.note == "keep this")
        #expect(highlights.last?.color == "green")
        try await repository.setNote("", forHighlight: second.id.rawValue)
        try await repository.setColor(.yellow, forHighlight: second.id.rawValue)
        highlights = try await repository.highlights(forItem: first.id.rawValue)
        #expect(highlights.last?.note == nil)
        #expect(highlights.last?.color == nil)

        #expect(try await firstValue(repository.highlightSummaries()) == [
            first.id.rawValue: HighlightSummary(count: 2, latest: "A second passage."),
        ])
        try await repository.deleteHighlight(first.id.rawValue)
        #expect(try await repository.highlights(forItem: first.id.rawValue).map(\.quote) == ["A second passage."])
        #expect(try await firstValue(repository.highlightSummaries())?.isEmpty == true)
        // The item stays, its page saved.
        #expect(try await repository.item(id: first.id.rawValue) != nil)
    }

    /// What the person is told after a pass: a highlight added, the same one again, one
    /// kept apart at Free's limit.
    @Test func eachSaveSaysWhatBecameOfIt() async throws {
        let first = highlight("One.")
        try await save(first)
        let added = try await save(highlight("Two.", at: 1), at: 1)
        #expect(added.notices.map(\.kind) == [.highlightAdded(count: 2)])
        let again = try await save(highlight("Two.", at: 2), at: 2)
        #expect(again.notices.map(\.kind) == [.sameHighlight])
        try await save(highlight("Three.", at: 3), at: 3)
        let fourth = highlight("Four.", at: 4)
        let limited = try await save(fourth, at: 4)
        #expect(limited.notices.map(\.kind) == [.highlightLimit])
        #expect(limited.notices.map(\.itemID) == [fourth.id.rawValue])
        #expect(limited.notices.first?.title == "An Essay")
    }

    /// Search finds an item by any of its highlights, and by a highlight's note.
    @Test func searchFindsAnyHighlight() async throws {
        let first = highlight("Attachment theory began with Bowlby.")
        try await save(first)
        let second = highlight("Secure bases let children explore.", at: 10)
        try await save(second, at: 10)
        try await repository.setNote("ainsworth strange situation", forHighlight: second.id.rawValue)
        #expect(try await repository.search("explore").map(\.id) == [first.id.rawValue])
        #expect(try await repository.search("ainsworth").map(\.id) == [first.id.rawValue])
        #expect(try await repository.search("bowlby").map(\.id) == [first.id.rawValue])
        try await repository.deleteHighlight(second.id.rawValue)
        #expect(try await repository.search("explore").isEmpty)
    }

    /// For the share sheet: each page's highlight count, as the page's item has it.
    @Test func eachPageSaysHowManyHighlightsItHas() async throws {
        let first = highlight("One.")
        try await save(first)
        try await save(highlight("Two.", on: URL(string: "https://example.com/essay#part-2"), at: 1), at: 1)
        let counts = try await repository.highlightCountsByLink()
        #expect(counts == ["example.com/essay": 2])
        // Its item in the Trash: no page a highlight would join.
        try await repository.setStatus(.trashed, forItem: first.id.rawValue)
        #expect(try await repository.highlightCountsByLink().isEmpty)
    }

    @Test func allHighlightsCopyAsMarkdown() {
        let highlights = [
            HighlightRecord(id: "a", itemID: "i", anchor: nil, quote: "First line.\nSecond line.", createdAt: start),
            HighlightRecord(id: "b", itemID: "i", anchor: nil, quote: "Another.", note: "Worth rereading.", createdAt: start),
        ]
        #expect(HighlightRecord.markdown(title: "An Essay", link: "https://example.com/essay", highlights: highlights) == """
            ## An Essay

            https://example.com/essay

            > First line.
            > Second line.

            > Another.

            Worth rereading.

            """)
    }

    /// Marked in a colour on the page (Pro): the highlight has it; the same words marked
    /// again in another take that one.
    @Test func aColourMarkedOnThePageIsTheHighlights() async throws {
        var first = highlight("The first passage.")
        first.highlightColor = "green"
        try await save(first, keepsAll: true)
        #expect(try await repository.highlights(forItem: first.id.rawValue).first?.color == "green")
        var again = highlight("The first passage.", at: 10)
        again.highlightColor = "yellow"
        try await save(again, keepsAll: true, at: 10)
        #expect(try await repository.highlights(forItem: first.id.rawValue).map(\.color) == [nil])
        // Not a colour Laterwise has: none.
        let odd = CaptureEnvelope(id: ULID(), device: "d", surface: .safariExtension, url: page, highlightColor: "red")
        #expect(odd.highlightColor == nil)
    }

    /// What the Safari extension draws: each page's highlights, in a file for its site.
    /// Made in Safari before Laterwise opens: drawn again on a reload, its colour changed by
    /// the same words marked again; the app's index, written from its library, replaces it.
    @Test func aHighlightJustMadeInSafariIsDrawnBeforeTheAppOpens() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "HighlightIndex-\(UUID().uuidString)")
        defer { HighlightIndex.clear(directory) }
        let essay = try #require(URL(string: "https://example.com/essay"))
        try HighlightIndex.write(["example.com/essay": [PageHighlight(id: "saved", exact: "The first passage.")]], to: directory)
        try HighlightIndex.add(PageHighlight(id: "pending-1", exact: "A second passage.", color: "blue"), for: essay, in: directory)
        try HighlightIndex.add(PageHighlight(id: "pending-2", exact: "A second\npassage.", color: "green"), for: essay, in: directory)
        let drawn = HighlightIndex.highlights(for: essay, in: directory)
        #expect(drawn.map(\.id) == ["saved", "pending-1"])
        #expect(drawn.last?.color == "green")
        try HighlightIndex.write(["example.com/essay": [PageHighlight(id: "saved", exact: "The first passage.")]], to: directory)
        #expect(HighlightIndex.highlights(for: essay, in: directory).map(\.id) == ["saved"])
    }

    @Test func eachSitesHighlightsAreKeptForTheExtension() async throws {
        let first = highlight("The first passage.")
        try await save(first)
        try await save(highlight("A second passage.", at: 10), at: 10)
        let other = highlight("Elsewhere.", on: URL(string: "https://news.example.org/story"), at: 20)
        try await save(other, at: 20)
        let index = try #require(try await firstValue(repository.highlightIndex()))
        #expect(index["example.com/essay"]?.map(\.exact) == ["The first passage.", "A second passage."])
        #expect(index["news.example.org/story"]?.map(\.id) == [other.id.rawValue])

        let directory = FileManager.default.temporaryDirectory.appending(path: "HighlightIndex-\(UUID().uuidString)")
        try HighlightIndex.write(index, to: directory)
        #expect(HighlightIndex.highlights(for: URL(string: "https://example.com/essay#top"), in: directory).count == 2)
        #expect(HighlightIndex.highlights(for: URL(string: "https://example.com/other"), in: directory).isEmpty)
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)).sorted()
        #expect(names == ["example.com.json", "news.example.org.json"])
        // A site left without highlights loses its file; Pro ended, all go.
        try HighlightIndex.write(index.filter { $0.key.hasPrefix("example.com") }, to: directory)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)) == ["example.com.json"])
        HighlightIndex.clear(directory)
        #expect(HighlightIndex.highlights(for: page, in: directory).isEmpty)

        // In the Trash: not drawn.
        try await repository.setStatus(.trashed, forItem: other.id.rawValue)
        #expect(try await firstValue(repository.highlightIndex())?["news.example.org/story"] == nil)
    }

    /// A page highlighted on two devices before either had the other's item: once both are
    /// here and the newer has rested, its highlights join the older, and it goes. Not one
    /// with anything else of the person's in it.
    @Test func aPageHighlightedOnTwoDevicesBecomesOneItem() async throws {
        func item(_ words: String, at seconds: TimeInterval, note: String? = nil) async throws -> String {
            let envelope = highlight(words, at: seconds)
            var made = ItemRecord(envelope: envelope, now: start.addingTimeInterval(seconds))
            made.note = note
            let record = made
            let row = HighlightRecord(envelope: envelope, itemID: record.id)
            try await database.writer.write { db in
                try record.insert(db)
                try row?.insert(db)
            }
            return record.id
        }
        let mac = try await item("Saved on the Mac.", at: 0)
        let phone = try await item("Saved on the iPhone.", at: 30)
        // Just arrived: left for its highlights to follow.
        #expect(try await repository.mergeItemsOfSamePage(now: start.addingTimeInterval(60)) == 0)
        #expect(try await repository.mergeItemsOfSamePage(now: start.addingTimeInterval(30 + 700)) == 1)
        #expect(try await repository.item(id: phone) == nil)
        let highlights = try await repository.highlights(forItem: mac)
        #expect(highlights.map(\.quote) == ["Saved on the Mac.", "Saved on the iPhone."])
        #expect(highlights.last?.id == phone + "~" + mac)
        #expect(try await repository.item(id: mac)?.resurfacedAt == start.addingTimeInterval(30))
        // Done again (the other device), nothing changes.
        #expect(try await repository.mergeItemsOfSamePage(now: start.addingTimeInterval(2000)) == 0)

        // One with the person's note stays.
        let noted = try await item("Saved with a note.", at: 40, note: "mine")
        #expect(try await repository.mergeItemsOfSamePage(now: start.addingTimeInterval(4000)) == 0)
        #expect(try await repository.item(id: noted) != nil)
    }

    /// dev.to changes articles without loading the page, and may leave the first one's
    /// canonical link in place: words selected on the next article never join the first,
    /// and the next is saved as its own page. Where the words are the first article's (its
    /// other address), they still join it.
    @Test func aCanonicalLinkLeftFromAnotherPageIsNotTrusted() async throws {
        let first = URL(string: "https://dev.to/someone/software-development-life-cycle-2cp2")!
        let next = URL(string: "https://dev.to/another/what-determines-agent-runtime-2nl8")!
        let saved = CaptureEnvelope(
            id: ULID(), capturedAt: start, device: "d", surface: .safariExtension, url: first, title: "SDLC Explained",
            selection: TextQuote(exact: "This is where the Software Development Life Cycle becomes important."),
            pageContext: PageContext(canonicalURL: first)
        )
        try await save(saved)
        let firstID = saved.id.rawValue
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: firstID) else { return }
            item.contentText = "Building software is not just about writing code. This is where the Software Development "
                + "Life Cycle becomes important. It gives teams phases, models and practices to follow."
            try item.update(db)
        }

        let words = "Because LLMs don't have a notion of time: they know how to read words like hour and minute."
        let onNext = CaptureEnvelope(
            id: ULID(), capturedAt: start.addingTimeInterval(60), device: "d", surface: .safariExtension, url: next,
            title: nil, selection: TextQuote(exact: words), pageContext: PageContext(canonicalURL: first)
        )
        let report = try await save(onNext, at: 60)
        #expect(report.addedHighlights.isEmpty)
        #expect(try await repository.highlights(forItem: firstID).count == 1)
        let item = try #require(try await repository.item(id: onNext.id.rawValue))
        #expect(item.canonicalURL == next.absoluteString)
        #expect(try await repository.highlights(forItem: onNext.id.rawValue).map(\.quote) == [words])

        // The first article at another address, naming its own canonical link: joins it.
        let elsewhere = CaptureEnvelope(
            id: ULID(), capturedAt: start.addingTimeInterval(120), device: "d", surface: .safariExtension,
            url: URL(string: "https://dev.to/someone/software-development-life-cycle-2cp2/amp")!, title: "SDLC Explained",
            selection: TextQuote(exact: "It gives teams phases, models and practices to follow."), pageContext: PageContext(canonicalURL: first)
        )
        let joined = try await save(elsewhere, at: 120)
        #expect(joined.addedHighlights.map(\.itemID) == [firstID])
    }

    @Test func entitiesAreReadAsTheirCharacters() {
        #expect(Ingestor.decodingEntities("don&#39;t &amp; won&#x2019;t &quot;x&quot;&nbsp;") == "don't & won\u{2019}t \"x\" ")
        #expect(Ingestor.decodingEntities("&bogus; &#xZZ;") == "&bogus; &#xZZ;")
    }
}
