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

/// Search by a paper's authors and keywords, and by Chinese and Japanese words anywhere in
/// a sentence (Docs/release_1.1.0.md §4, B1 and B2).
struct SearchTermsTests {
    let database: LibraryDatabase
    var repository: ItemRepository { ItemRepository(database: database) }
    let now = Date(timeIntervalSince1970: 1_791_000_000)

    init() throws {
        database = try LibraryDatabase.inMemory()
    }

    @discardableResult
    func insert(title: String, daysAgo: Double = 0, _ configure: (inout ItemRecord) -> Void = { _ in }) async throws -> String {
        var item = ItemRecord(
            envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, title: title),
            now: now
        )
        item.createdAt = now.addingTimeInterval(-daysAgo * 86_400)
        configure(&item)
        let record = item
        try await database.writer.write { db in try record.insert(db) }
        return record.id
    }

    func search(_ text: String) async throws -> [String] {
        try await repository.lexicalMatches(for: SearchQuery(text: text))
    }

    func refreshAll() async throws {
        while try await repository.refreshSearchTerms() > 0 {}
    }

    // MARK: Pairs

    @Test func runsAreWrittenAsTheirPairs() {
        #expect(SearchTerms.pairs(of: "成年人的依恋") == "成年 年人 人的 的依 依恋 恋")
        #expect(SearchTerms.pairs(of: "Swift 并发 and 我") == "并发 发 我")
        #expect(SearchTerms.pairs(of: "読み込み中です") == "読み み込 込み み中 中で です す")
        #expect(SearchTerms.pairs(of: "Only English here").isEmpty)
        #expect(SearchTerms.pairs(of: "一二三四五六", limit: 3) == "一二 二三 三")
    }

    @Test func aQueryIsReadAsWordsAndRuns() {
        #expect(SearchTerms.terms(in: "Swift 并发编程 tips") == [.word("Swift"), .run("并发编程"), .word("tips")])
        #expect(SearchTerms.terms(in: "依恋") == [.run("依恋")])
        #expect(SearchTerms.pairsPattern(for: "依恋关系") == "pairs : \"依恋 恋关 关系\"")
        #expect(SearchTerms.pairsPattern(for: "依") == "pairs : 依*")
    }

    // MARK: Search

    @Test func chineseWordsAreFoundMidSentence() async throws {
        let attachment = try await insert(title: "成年人的依恋关系") { $0.text = "安全型依恋的特点是信任。" }
        let other = try await insert(title: "依赖注入入门")
        try await refreshAll()
        #expect(try await search("依恋") == [attachment])
        #expect(try await search("关系") == [attachment])
        #expect(try await search("信任") == [attachment])
        // One character: any word it's in.
        #expect(Set(try await search("依")) == [attachment, other])
        // Not two characters apart.
        #expect(try await search("依关").isEmpty)
        // A run at a sentence's start is still found by the text itself, before its terms exist.
        let fresh = try await insert(title: "注意力机制详解")
        #expect(try await search("注意力").contains(fresh))
    }

    @Test func japaneseWordsAreFoundMidSentence() async throws {
        let item = try await insert(title: "機械学習の基礎を学ぶ")
        try await refreshAll()
        #expect(try await search("学習") == [item])
        #expect(try await search("基礎") == [item])
    }

    @Test func aPaperIsFoundByItsAuthorsKeywordsAndDOI() async throws {
        let paper = try await insert(title: "Attention Is All You Need") {
            $0.typedFields = TypedFields(article: ArticleFields(
                author: "Ashish Vaswani, Noam Shazeer", abstract: "The dominant sequence transduction models…",
                venue: "NeurIPS", doi: "10.5555/3295222.3295349", keywords: ["Transformer", "self-attention"]
            ))
            $0.keywords = ["machine translation"]
        }
        try await insert(title: "Unrelated note")
        try await refreshAll()
        #expect(try await search("Vaswani") == [paper])
        #expect(try await search("neurips") == [paper])
        #expect(try await search("10.5555/3295222") == [paper])
        #expect(try await search("self-attention") == [paper])
        #expect(try await search("translation") == [paper])
        // Each word somewhere else: the author in the facets, the other in the title.
        #expect(try await search("Shazeer attention") == [paper])
        #expect(try await search("Shazeer recipes").isEmpty)
    }

    @Test func aMixedQueryNeedsEveryPart() async throws {
        let swift = try await insert(title: "Swift 并发编程指南")
        try await insert(title: "Kotlin 并发编程指南")
        try await refreshAll()
        #expect(try await search("Swift 编程") == [swift])
    }

    @Test func filtersStillApply() async throws {
        try await insert(title: "旧的依恋笔记") { $0.status = .trashed }
        try await refreshAll()
        #expect(try await search("依恋").isEmpty)
    }

    // MARK: Keeping them current

    @Test func changesMakeTermsOutOfDateAndTheyAreMadeAgain() async throws {
        let id = try await insert(title: "笔记")
        try await refreshAll()
        #expect(try await search("依恋").isEmpty)

        // The person retitles it.
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE item SET userTitle = ? WHERE id = ?", arguments: ["依恋理论笔记", id])
        }
        #expect(try await repository.refreshSearchTerms() == 1)
        #expect(try await search("理论") == [id])

        // A highlight added, then removed.
        let highlight = HighlightRecord(id: "h1", itemID: id, anchor: nil, quote: "安全基地的概念", createdAt: now)
        try await database.writer.write { db in try highlight.insert(db) }
        #expect(try await repository.refreshSearchTerms() == 1)
        #expect(try await search("基地") == [id])
        try await database.writer.write { db in _ = try HighlightRecord.deleteOne(db, key: "h1") }
        #expect(try await repository.refreshSearchTerms() == 1)
        #expect(try await search("基地").isEmpty)

        // Nothing changed: nothing to make.
        #expect(try await repository.refreshSearchTerms() == 0)
    }

    @Test func deletingAnItemDeletesItsTerms() async throws {
        let id = try await insert(title: "依恋")
        try await refreshAll()
        try await database.writer.write { db in _ = try ItemRecord.deleteOne(db, key: id) }
        let left = try await database.writer.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM search_terms") }
        #expect(left == 0)
    }

    /// The terms stay on this device: no sync trigger reads them, so no record is sent.
    @Test func termsAreNeverSynced() async throws {
        try await insert(title: "依恋")
        try await refreshAll()
        let triggers = try await database.writer.read { db in
            try String.fetchAll(db, sql: "SELECT sql FROM sqlite_master WHERE type = 'trigger' AND name GLOB 'sync_*'")
        }
        #expect(!triggers.isEmpty)
        #expect(triggers.allSatisfy { !$0.contains("search_terms") })
    }
}
