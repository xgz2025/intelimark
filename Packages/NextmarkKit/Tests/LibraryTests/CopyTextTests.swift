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
@testable import Library

/// Search finds an article by any word of its reading copy, not only the start of the
/// page Safari shared (1.1.1).
struct CopyTextTests {
    let database: LibraryDatabase
    var repository: ItemRepository { ItemRepository(database: database) }
    let now = Date(timeIntervalSince1970: 1_791_000_000)

    init() throws {
        database = try LibraryDatabase.inMemory()
    }

    @discardableResult
    func insert(title: String, contentText: String? = nil, daysAgo: Double = 0, withCopy: Bool = false) async throws -> String {
        var item = ItemRecord(
            envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, title: title),
            now: now
        )
        item.createdAt = now.addingTimeInterval(-daysAgo * 86_400)
        item.contentText = contentText
        let record = item
        try await database.writer.write { db in
            try record.insert(db)
            if withCopy { try AttachmentRecord.readingCopy(itemID: record.id, byteSize: 1_000).upsert(db) }
        }
        return record.id
    }

    func search(_ text: String) async throws -> [String] {
        try await repository.lexicalMatches(for: SearchQuery(text: text))
    }

    /// An article whose words past the start are only in its copy.
    static let longArticle = String(repeating: "Opening paragraph about pizza ovens and dough. ", count: 120)
        + "Near the end the author finally names the zucchini flowers they fried."

    @Test func aWordDeepInTheCopyFindsTheArticle() async throws {
        let id = try await insert(title: "My pizza week", contentText: String(Self.longArticle.prefix(4_000)), withCopy: true)
        try await insert(title: "Something else", contentText: "nothing here")
        #expect(try await search("zucchini").isEmpty)

        try await repository.saveCopyText(Self.longArticle, forItem: id)
        #expect(try await search("zucchini") == [id])
        #expect(try await search("zucch") == [id])  // as a prefix, as everywhere in search
        #expect(try await search("pizza zucchini") == [id])
        // Words in different places: the title and the copy.
        #expect(try await search("week flowers") == [id])
    }

    @Test func chineseAndJapaneseInTheCopyAreFoundAnywhereInASentence() async throws {
        let id = try await insert(title: "依恋", withCopy: true)
        try await repository.saveCopyText("第一段。很多年以后，他写下了成年人的依恋关系这一章。", forItem: id)
        #expect(try await search("依恋关系") == [id])
        #expect(try await search("写下") == [id])
        #expect(try await search("没有的词").isEmpty)
    }

    @Test func copiesWithoutTextAreReadInTheBackgroundOnce() async throws {
        let old = try await insert(title: "Old article", daysAgo: 3, withCopy: true)
        let new = try await insert(title: "New article", daysAgo: 1, withCopy: true)
        try await insert(title: "A note, no copy")
        #expect(try await repository.copyTextsNeeded() == [new, old])

        try await repository.saveCopyText("text of the new one", forItem: new)
        // No copy on this device: kept empty, and not looked for again.
        try await repository.saveCopyText(nil, forItem: old)
        #expect(try await repository.copyTextsNeeded().isEmpty)

        // Its copy arrived from iCloud: read again.
        try await database.writer.write { db in try CopyText.markStale(itemID: old, in: db) }
        #expect(try await repository.copyTextsNeeded() == [old])
    }

    @Test func aWordFarIntoALongPaperFindsIt() async throws {
        // A 74-page paper is about 210,000 characters; its words past 30,000 count too.
        let filler = String(repeating: "Deep networks generalize when their fits cohere. ", count: 3_000)
        let paper = filler + "We then train PlainCNN, an open source baseline, on the same data. " + filler
        #expect(paper.count > 250_000)
        let id = try await insert(title: "Why does deep learning generalize?", withCopy: true)
        try await insert(title: "Something else", contentText: "an open door")
        try await repository.saveCopyText(paper, forItem: id)
        #expect(try await search("PlainCNN") == [id])
        #expect(try await search("open source") == [id])
    }

    @Test func laterSearchFindsItsItemsByTheirCopy() async throws {
        let later = try await insert(title: "Saved for later", withCopy: true)
        let done = try await insert(title: "Read already", withCopy: true)
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE item SET status = ? WHERE id = ?", arguments: [ItemStatus.done.rawValue, done])
        }
        try await repository.saveCopyText("a chapter on sourdough starters", forItem: later)
        try await repository.saveCopyText("another chapter on sourdough starters", forItem: done)
        let query = SearchQuery(text: "sourdough", statuses: [.inbox, .active])
        #expect(try await repository.lexicalMatches(for: query) == [later])
    }

    @Test func copiesReadBeforeWholePapersAreReadAgain() async throws {
        let id = try await insert(title: "Cut at 30,000", withCopy: true)
        try await database.writer.write { db in
            try db.execute(
                sql: "INSERT INTO copy_text (itemID, text, pairs, version) VALUES (?, 'first part', '', 1)",
                arguments: [id]
            )
        }
        #expect(try await repository.copyTextsNeeded() == [id])
    }

    @Test func aCopyTextIsKeptToItsLimit() async throws {
        let id = try await insert(title: "Long", withCopy: true)
        try await repository.saveCopyText(String(repeating: "a", count: CopyText.maxCharacters + 500), forItem: id)
        let kept = try await database.writer.read { db in
            try String.fetchOne(db, sql: "SELECT text FROM copy_text WHERE itemID = ?", arguments: [id])
        }
        #expect(kept?.count == CopyText.maxCharacters)
    }

    @Test func aDeletedItemTakesItsCopyTextWithIt() async throws {
        let id = try await insert(title: "Gone soon", withCopy: true)
        try await repository.saveCopyText("ephemeral marmalade", forItem: id)
        #expect(try await search("marmalade") == [id])
        _ = try await database.writer.write { db in try ItemRecord.deleteOne(db, key: id) }
        #expect(try await search("marmalade").isEmpty)
        let rows = try await database.writer.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM copy_text") }
        #expect(rows == 0)
    }

    @Test func aTrashedItemIsNotFoundByItsCopy() async throws {
        let id = try await insert(title: "Trashed", withCopy: true)
        try await repository.saveCopyText("rhubarb crumble", forItem: id)
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE item SET status = ? WHERE id = ?", arguments: [ItemStatus.trashed.rawValue, id])
        }
        #expect(try await search("rhubarb").isEmpty)
    }

    @Test func savingForAMissingItemDoesNothing() async throws {
        try await repository.saveCopyText("orphan", forItem: "missing")
        let rows = try await database.writer.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM copy_text") }
        #expect(rows == 0)
    }
}
