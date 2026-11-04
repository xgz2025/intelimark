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

extension ItemRepository {
    /// How long an item rests before it's merged: its highlights may still be on their way
    /// from the device that saved it.
    static let mergeRest: TimeInterval = 10 * 60

    /// Items for the same page that each have highlights, saved on two devices before
    /// either had the other's (Docs/highlights.md): the newer ones' highlights join the
    /// oldest, which stands for the page, and the newer go. Every device does the same and
    /// keeps the same one, so they agree. Not one the person put anything else in (a note,
    /// a title, a reminder, a group of theirs): it stays as it is. Returns how many went.
    @discardableResult
    public func mergeItemsOfSamePage(now: Date = Date()) async throws -> Int {
        try await database.writer.write { db in
            let items = try ItemRecord
                .filter(sql: "status NOT IN ('trashed', 'log') AND canonicalURL IS NOT NULL")
                .fetchAll(db)
            let highlights = Dictionary(grouping: try HighlightRecord.fetchAll(db), by: \.itemID)
            var pages: [String: [ItemRecord]] = [:]
            for item in items where highlights[item.id] != nil {
                guard let key = SavedLinks.key(item.canonicalURL.flatMap { URL(string: $0) }) else { continue }
                pages[key, default: []].append(item)
            }
            var merged = 0
            for group in pages.values where group.count > 1 {
                let ordered = group.sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
                guard var survivor = ordered.first else { continue }
                var kept = highlights[survivor.id] ?? []
                var changed = false
                for other in ordered.dropFirst() {
                    guard now.timeIntervalSince(other.updatedAt) > Self.mergeRest, try Self.holdsOnlyHighlights(other, db: db) else {
                        continue
                    }
                    for highlight in highlights[other.id] ?? [] where !kept.contains(where: { $0.hasSameWords(as: highlight.quote) }) {
                        // Under an ID every device gives it alike.
                        var copy = highlight
                        copy.id = highlight.id + "~" + survivor.id
                        copy.itemID = survivor.id
                        try copy.insert(db, onConflict: .ignore)
                        kept.append(copy)
                    }
                    if survivor.intent == nil { survivor.intent = other.intent }
                    let latest = max(survivor.resurfacedAt ?? survivor.createdAt, other.resurfacedAt ?? other.createdAt)
                    if latest > survivor.createdAt { survivor.resurfacedAt = latest }
                    _ = try other.delete(db)
                    merged += 1
                    changed = true
                }
                if changed {
                    survivor.updatedAt = now
                    try survivor.update(db)
                    // Understood again with its highlights all together.
                    try Self.queue(.understand, forItem: survivor.id, now: now, db: db)
                }
            }
            return merged
        }
    }

    /// Nothing of the person's in it but its highlights (and the intent they chose).
    static func holdsOnlyHighlights(_ item: ItemRecord, db: Database) throws -> Bool {
        guard item.note == nil, item.userTitle == nil, item.pinned == false else { return false }
        let actions = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM action WHERE itemID = ?", arguments: [item.id]) ?? 0
        let ownGroups = try Int.fetchOne(
            db, sql: "SELECT COUNT(*) FROM membership WHERE itemID = ? AND locked = 1", arguments: [item.id]
        ) ?? 0
        return actions == 0 && ownGroups == 0
    }
}
