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
import GRDB
import Model

/// The storage half of hybrid search (Docs/architecture.md §9): full-text matches,
/// vectors for the semantic scan, and the filters both share. Ranking and fusion
/// live in the `Search` module.
extension ItemRepository {
    /// Full-text search with prefix matching, ranked by BM25.
    public func search(_ text: String, limit: Int = 50) async throws -> [ItemRecord] {
        let ids = try await lexicalMatches(for: SearchQuery(text: text), limit: limit)
        return try await items(ids: ids)
    }

    /// IDs of items whose text matches every word of the query (as prefixes) and
    /// that pass its filters, best BM25 match first.
    public func lexicalMatches(for query: SearchQuery, limit: Int = 100) async throws -> [String] {
        let text = query.trimmedText
        guard !text.isEmpty else { return [] }
        return try await database.writer.read { db in
            let filter = Self.filterSQL(query)
            var ranked: [String] = []
            if let pattern = FTS5Pattern(matchingAllPrefixesIn: text) {
                ranked = try Self.rankedMatches(db, pattern: pattern, filter: filter, limit: limit)
            }
            guard ranked.count < limit else { return ranked }
            // Then those found only by their facets or their Chinese and Japanese in pairs, or by
            // each word in a different place (the title, a highlight, the authors): newest first.
            let found = Set(ranked)
            let more = try Self.termMatches(db, text: text, filter: filter, limit: limit)
            return ranked + more.filter { !found.contains($0) }.prefix(limit - ranked.count)
        }
    }

    /// The item's own text, any of its highlights (Docs/highlights.md), or its reading
    /// copy's text (1.1.1): its best match.
    static func rankedMatches(
        _ db: Database, pattern: FTS5Pattern, filter: (sql: String, values: [DatabaseValue]), limit: Int
    ) throws -> [String] {
        try String.fetchAll(
            db,
            sql: """
                SELECT id FROM (
                    SELECT item.id AS id, bm25(item_fts) AS rank FROM item
                    JOIN item_fts ON item_fts.rowid = item.rowid
                    WHERE item_fts MATCH ? AND \(filter.sql)
                    UNION ALL
                    SELECT item.id AS id, bm25(highlight_fts) AS rank FROM highlight_fts
                    JOIN highlight ON highlight.rowid = highlight_fts.rowid
                    JOIN item ON item.id = highlight.itemID
                    WHERE highlight_fts MATCH ? AND \(filter.sql)
                    UNION ALL
                    SELECT item.id AS id, bm25(copy_text_fts) AS rank FROM copy_text_fts
                    JOIN copy_text ON copy_text.rowid = copy_text_fts.rowid
                    JOIN item ON item.id = copy_text.itemID
                    WHERE copy_text_fts MATCH ? AND \(filter.sql)
                )
                GROUP BY id
                ORDER BY MIN(rank)
                LIMIT ?
                """,
            arguments: StatementArguments(
                [pattern.databaseValue] + filter.values + [pattern.databaseValue] + filter.values
                    + ["text : (\(pattern.rawPattern))".databaseValue] + filter.values + [limit.databaseValue]
            )
        )
    }

    /// Items with every word or run of the query somewhere search reads: their text, a
    /// highlight, their facets, their reading copy, or (a run) their Chinese and Japanese
    /// in pairs, the copy's included.
    static func termMatches(
        _ db: Database, text: String, filter: (sql: String, values: [DatabaseValue]), limit: Int
    ) throws -> [String] {
        var conditions: [String] = []
        var values: [DatabaseValue] = []
        let inText = "item.rowid IN (SELECT rowid FROM item_fts WHERE item_fts MATCH ?)"
        let inHighlight = """
            item.id IN (SELECT highlight.itemID FROM highlight_fts
                JOIN highlight ON highlight.rowid = highlight_fts.rowid WHERE highlight_fts MATCH ?)
            """
        let inTerms = """
            item.id IN (SELECT search_terms.itemID FROM search_terms_fts
                JOIN search_terms ON search_terms.rowid = search_terms_fts.rowid WHERE search_terms_fts MATCH ?)
            """
        let inCopy = """
            item.id IN (SELECT copy_text.itemID FROM copy_text_fts
                JOIN copy_text ON copy_text.rowid = copy_text_fts.rowid WHERE copy_text_fts MATCH ?)
            """
        for term in SearchTerms.terms(in: text) {
            switch term {
            case .word(let word):
                guard let pattern = FTS5Pattern(matchingAllPrefixesIn: word) else { continue }
                conditions.append("(\(inText) OR \(inHighlight) OR \(inTerms) OR \(inCopy))")
                values += [
                    pattern.databaseValue, pattern.databaseValue, "facets : (\(pattern.rawPattern))".databaseValue,
                    "text : (\(pattern.rawPattern))".databaseValue,
                ]
            case .run(let run):
                guard let pairs = SearchTerms.pairsPattern(for: run) else { continue }
                // A run at a word's start is found in the text itself, too.
                if let pattern = FTS5Pattern(matchingAllPrefixesIn: run) {
                    conditions.append("(\(inText) OR \(inHighlight) OR \(inTerms) OR \(inCopy))")
                    values += [pattern.databaseValue, pattern.databaseValue, pairs.databaseValue, pairs.databaseValue]
                } else {
                    conditions.append("(\(inTerms) OR \(inCopy))")
                    values += [pairs.databaseValue, pairs.databaseValue]
                }
            }
        }
        guard !conditions.isEmpty else { return [] }
        return try String.fetchAll(
            db,
            sql: """
                SELECT item.id FROM item
                WHERE \(filter.sql) AND \(conditions.joined(separator: " AND "))
                ORDER BY item.createdAt DESC
                LIMIT ?
                """,
            arguments: StatementArguments(filter.values + values + [limit.databaseValue])
        )
    }

    // MARK: Search terms

    /// Makes the search terms of items that have none, or out-of-date ones (an item or its
    /// highlights changed, or what's kept changed): a few at a time, newest first. Returns
    /// how many were made; call again until it's 0.
    @discardableResult
    public func refreshSearchTerms(limit: Int = 25) async throws -> Int {
        try await database.writer.write { db in
            let ids = try String.fetchAll(
                db,
                sql: """
                    SELECT item.id FROM item
                    LEFT JOIN search_terms ON search_terms.itemID = item.id
                    WHERE search_terms.itemID IS NULL OR search_terms.stale > 0 OR search_terms.version < ?
                    ORDER BY item.createdAt DESC
                    LIMIT ?
                    """,
                arguments: [SearchTerms.version, limit]
            )
            for id in ids {
                guard let item = try ItemRecord.fetchOne(db, key: id) else { continue }
                let highlights = try Self.highlights(forItem: id, db: db)
                try db.execute(
                    sql: """
                        INSERT INTO search_terms (itemID, facets, pairs, version, stale) VALUES (?, ?, ?, ?, 0)
                        ON CONFLICT (itemID) DO UPDATE SET
                            facets = excluded.facets, pairs = excluded.pairs, version = excluded.version, stale = 0
                        """,
                    arguments: [
                        id, SearchTerms.facets(for: item), SearchTerms.pairs(for: item, highlights: highlights),
                        SearchTerms.version,
                    ]
                )
            }
            return ids.count
        }
    }

    // MARK: Reading copies' text

    /// Items whose reading copy's text search doesn't have yet (or has from an older way
    /// of reading it): with a copy on this device, or one from iCloud. Newest first.
    public func copyTextsNeeded(limit: Int = 25) async throws -> [String] {
        try await database.writer.read { db in
            try String.fetchAll(
                db,
                sql: """
                    SELECT item.id FROM item
                    LEFT JOIN copy_text ON copy_text.itemID = item.id
                    WHERE (copy_text.itemID IS NULL OR copy_text.version < ?)
                      AND EXISTS (SELECT 1 FROM attachment WHERE attachment.id IN (item.id || '-reader', item.id || '-readerpack'))
                    ORDER BY item.createdAt DESC
                    LIMIT ?
                    """,
                arguments: [CopyText.version, limit]
            )
        }
    }

    /// Keeps the text of the item's reading copy for search: nil where it has none on
    /// this device, so it isn't looked for again until a copy is made or arrives.
    public func saveCopyText(_ text: String?, forItem itemID: String) async throws {
        let kept = text.map { String($0.prefix(CopyText.maxCharacters)) } ?? ""
        let pairs = SearchTerms.pairs(of: kept, limit: CopyText.maxPairedCharacters)
        try await database.writer.write { db in
            guard try ItemRecord.exists(db, key: itemID) else { return }
            try db.execute(
                sql: """
                    INSERT INTO copy_text (itemID, text, pairs, version) VALUES (?, ?, ?, ?)
                    ON CONFLICT (itemID) DO UPDATE SET
                        text = excluded.text, pairs = excluded.pairs, version = excluded.version
                    """,
                arguments: [itemID, kept, pairs, CopyText.version]
            )
        }
    }

    /// IDs of items that pass the query's filters, newest first: what search shows
    /// before anything is typed.
    public func recentMatches(for query: SearchQuery, limit: Int = 100) async throws -> [String] {
        try await database.writer.read { db in
            let filter = Self.filterSQL(query)
            return try String.fetchAll(
                db,
                sql: "SELECT item.id FROM item WHERE \(filter.sql) ORDER BY item.createdAt DESC LIMIT ?",
                arguments: StatementArguments(filter.values + [limit.databaseValue])
            )
        }
    }

    /// Vectors from one embedding model for the items that pass the query's filters.
    public func vectors(modelID: String, matching query: SearchQuery) async throws -> [StoredVector] {
        try await database.writer.read { db in
            let filter = Self.filterSQL(query)
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT embedding.itemID, embedding.vector FROM embedding
                    JOIN item ON item.id = embedding.itemID
                    WHERE embedding.modelID = ? AND \(filter.sql)
                    """,
                arguments: StatementArguments([modelID.databaseValue] + filter.values)
            )
            return rows.map { row in
                let itemID: String = row["itemID"]
                let blob: Data = row["vector"]
                return StoredVector(itemID: itemID, vector: VectorBlob.decode(blob))
            }
        }
    }

    /// Items in the order of `ids`; IDs of deleted items are skipped.
    public func items(ids: [String]) async throws -> [ItemRecord] {
        guard !ids.isEmpty else { return [] }
        let records = try await database.writer.read { db in try ItemRecord.fetchAll(db, keys: ids) }
        let byID = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { byID[$0] }
    }

    // MARK: Embeddings

    /// Stores an item's vector, replacing any from an earlier model.
    public func saveEmbedding(_ vector: [Float], modelID: String, forItem id: String) async throws {
        try await database.writer.write { db in
            guard try ItemRecord.exists(db, key: id) else { return }
            try EmbeddingRecord.filter(Column("itemID") == id).deleteAll(db)
            try EmbeddingRecord(itemID: id, modelID: modelID, vector: vector).insert(db)
        }
    }

    public func embedding(forItem id: String) async throws -> EmbeddingRecord? {
        try await database.writer.read { db in
            try EmbeddingRecord.filter(Column("itemID") == id).fetchOne(db)
        }
    }

    /// The embedding models that have stored vectors.
    public func embeddingModelIDs() async throws -> [String] {
        try await database.writer.read { db in
            try String.fetchAll(db, sql: "SELECT DISTINCT modelID FROM embedding ORDER BY modelID")
        }
    }

    /// Items to embed (again): those without a vector, plus those whose vector came
    /// from one of `staleModelIDs` (e.g. a model revision replaced by an OS update).
    /// Items with a pending job are skipped; the pipeline embeds them anyway.
    public func itemIDsNeedingEmbedding(staleModelIDs: [String] = [], limit: Int = 200) async throws -> [String] {
        try await database.writer.read { db in
            let stale = staleModelIDs.isEmpty ? "0" : "embedding.modelID IN (\(Self.placeholders(staleModelIDs.count)))"
            return try String.fetchAll(
                db,
                sql: """
                    SELECT item.id FROM item
                    LEFT JOIN embedding ON embedding.itemID = item.id
                    WHERE item.status <> 'trashed'
                      AND (embedding.itemID IS NULL OR \(stale))
                      AND NOT EXISTS (SELECT 1 FROM job WHERE job.itemID = item.id)
                      AND \(LibraryDatabase.notSkipped(.embed, column: "item.id"))
                    ORDER BY item.createdAt DESC
                    LIMIT ?
                    """,
                arguments: StatementArguments(
                    staleModelIDs.map(\.databaseValue) + [LibraryDatabase.osVersion.databaseValue, limit.databaseValue]
                )
            )
        }
    }

    // MARK: Filters

    /// The query's filters as a SQL condition on `item`, with its arguments.
    static func filterSQL(_ query: SearchQuery) -> (sql: String, values: [DatabaseValue]) {
        var conditions: [String] = []
        var values: [DatabaseValue] = []

        /// "expression IN (?, …)", binding the values; nil when there are none.
        func inList(_ expression: String, _ rawValues: [String]) -> String? {
            guard !rawValues.isEmpty else { return nil }
            values += rawValues.sorted().map(\.databaseValue)
            return "\(expression) IN (\(placeholders(rawValues.count)))"
        }

        conditions.append(inList("item.status", query.statuses.map(\.rawValue)) ?? "item.status <> 'trashed'")
        // One "kind" facet: an item matches if either its content or its capture kind is chosen.
        let kindClauses = [
            inList("item.semanticKind", query.kinds.map(\.rawValue)),
            inList("item.kind", query.captureKinds.map(\.rawValue)),
        ].compactMap { $0 }
        if !kindClauses.isEmpty {
            conditions.append("(\(kindClauses.joined(separator: " OR ")))")
        }
        // The user's intent wins; the suggested one stands in until they pick one.
        if let clause = inList("COALESCE(item.intent, item.suggestedIntent)", query.intents.map(\.rawValue)) {
            conditions.append(clause)
        }
        if let interval = query.savedWithin {
            conditions.append("item.createdAt >= ? AND item.createdAt <= ?")
            values += [interval.start.databaseValue, interval.end.databaseValue]
        }
        if let site = query.site?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !site.isEmpty {
            conditions.append(
                "(instr(lower(COALESCE(item.siteName, '')), ?) > 0 OR instr(lower(COALESCE(item.canonicalURL, '')), ?) > 0)"
            )
            values += [site.databaseValue, site.databaseValue]
        }
        return (conditions.joined(separator: " AND "), values)
    }

    static func placeholders(_ count: Int) -> String {
        Array(repeating: "?", count: count).joined(separator: ", ")
    }
}

/// A reading copy's text, kept for search (1.1.1).
public enum CopyText {
    /// Raised when how a copy is read changes: every copy is read again. 2: whole
    /// papers and books, not their first 30,000 characters.
    public static let version = 2
    /// The most kept of a copy: a long paper or a short book whole (a 74-page paper is
    /// about 210,000), so a word from its end finds it.
    public static let maxCharacters = 400_000
    /// The most Chinese and Japanese kept in pairs: a long article or a short book.
    public static let maxPairedCharacters = 120_000

    /// Marks the item's copy text to be read again: a copy arrived from iCloud.
    public static func markStale(itemID: String, in db: Database) throws {
        try db.execute(sql: "UPDATE copy_text SET version = 0 WHERE itemID = ?", arguments: [itemID])
    }
}
