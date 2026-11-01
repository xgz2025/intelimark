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

    @Test func theSameWordsAgainAreKeptOnce() async throws {
        let first = highlight("The first passage.")
        try await save(first)
        let report = try await save(highlight("The  first\npassage.", at: 30), at: 30)
        #expect(report.alreadySaved.map(\.itemID) == [first.id.rawValue])
        #expect(report.addedHighlights.isEmpty)
        #expect(try await repository.highlights(forItem: first.id.rawValue).count == 1)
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

        // With Pro, the next joins the page's latest item.
        let fifth = highlight("Five.", at: 4)
        let pro = try await save(fifth, keepsAll: true, at: 4)
        #expect(pro.ingested == [fourth.id.rawValue])
        #expect(pro.overHighlightLimit.isEmpty)
        #expect(try await repository.highlights(forItem: fourth.id.rawValue).count == 2)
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
}
