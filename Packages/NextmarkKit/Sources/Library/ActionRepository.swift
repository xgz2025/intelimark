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

/// An open action with what it belongs to, for the Next Actions list (PRD A4).
public struct ActionContext: Sendable, Identifiable, Hashable {
    public var action: ActionRecord
    public var itemTitle: String?
    public var groupTitle: String?
    public var groupEmoji: String?
    /// Its item is marked Done: a reminder the person set for it no longer rings.
    public var itemIsDone = false
    /// What its item is (an article, a product, a show), for the reminder's icon.
    public var itemStyle: ItemCard.Style?
    /// Its item's figure: a product's price.
    public var itemFigure: String?

    public var id: String { action.id }

    /// A reminder whose words are only "Read it" or "Come back to it": shown as its item,
    /// the verb told by an icon, not the same words on every row.
    public var namesItsItem: Bool {
        guard action.itemID != nil, let itemTitle, !itemTitle.isEmpty else { return false }
        return ReadReminder.isBareTitle(action.title)
    }

    /// The row's first line: the item, for a bare reminder; else the action's own words.
    public var headline: String {
        namesItsItem ? itemTitle ?? action.title : action.title
    }

    /// Under it: the group or item it's for, unless the headline already is the item.
    public var subject: String? {
        if let groupTitle { return [groupEmoji, groupTitle].compactMap { $0 }.joined(separator: " ") }
        return namesItsItem ? nil : itemTitle
    }
}

/// What completing an action finished: when it was the last open action of its
/// item or group, the UI offers to mark that done too (PRD A5).
public struct ActionCompletion: Sendable, Equatable {
    public var finishedItemID: String?
    public var finishedGroupID: String?

    public init(finishedItemID: String? = nil, finishedGroupID: String? = nil) {
        self.finishedItemID = finishedItemID
        self.finishedGroupID = finishedGroupID
    }
}

/// Actions on items and groups (PRD A1, A2, A5).
public struct ActionRepository: Sendable {
    public let database: LibraryDatabase

    public init(database: LibraryDatabase) {
        self.database = database
    }

    /// Open reminders set for a time (`ReadReminder`), still ahead: what Free counts.
    /// Not those of items marked Done or in the Trash, which don't ring.
    public func timedReminderCount(now: Date = Date()) async throws -> Int {
        try await database.writer.read { db in
            let reminders = try ActionRecord
                .filter(Column("status") == ActionStatus.open.rawValue && Column("remindAt") > now)
                .fetchAll(db)
                .filter(\.isTimedReminder)
            let finished = Set(try String.fetchAll(db, sql: "SELECT id FROM item WHERE status IN (?, ?)", arguments: [
                ItemStatus.done.rawValue, ItemStatus.trashed.rawValue,
            ]))
            return reminders.filter { $0.itemID.map { !finished.contains($0) } ?? true }.count
        }
    }

    public func action(id: String) async throws -> ActionRecord? {
        try await database.writer.read { db in try ActionRecord.fetchOne(db, key: id) }
    }

    /// A reminder to come back to an item at `date`.
    @discardableResult
    public func remind(itemID: String, at date: Date, title: String = ReadReminder.actionTitle, now: Date = Date()) async throws -> String {
        try await add(title: title, dueAt: date, itemID: itemID, origin: .user, remindAt: date, now: now)
    }

    @discardableResult
    public func add(
        title: String,
        dueAt: Date? = nil,
        itemID: String? = nil,
        groupID: String? = nil,
        origin: ActionOrigin = .user,
        remindAt: Date? = nil,
        now: Date = Date()
    ) async throws -> String {
        let action = ActionRecord(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            dueAt: dueAt, itemID: itemID, groupID: groupID, origin: origin, remindAt: remindAt, now: now
        )
        try await database.writer.write { db in try action.insert(db) }
        return action.id
    }

    /// Confirms a suggestion with one tap (PRD A2).
    @discardableResult
    public func accept(_ suggestion: SuggestedAction, groupID: String? = nil, now: Date = Date()) async throws -> String {
        try await add(
            title: suggestion.title, dueAt: suggestion.dueAt,
            itemID: suggestion.itemID, groupID: groupID, origin: .aiAccepted, now: now
        )
    }

    /// Turns a suggestion down; it is remembered so it isn't suggested again.
    public func dismiss(_ suggestion: SuggestedAction, groupID: String? = nil, now: Date = Date()) async throws {
        let action = ActionRecord(
            title: suggestion.title, dueAt: suggestion.dueAt, itemID: suggestion.itemID,
            groupID: groupID, status: .dismissed, origin: .aiSuggested, now: now
        )
        try await database.writer.write { db in try action.insert(db) }
    }

    /// Titles (lowercased) of every action on these items or this group, whatever
    /// their status: suggestions with these titles are not offered again.
    public func knownTitles(itemIDs: [String] = [], groupID: String? = nil) async throws -> Set<String> {
        try await database.writer.read { db in
            var request = ActionRecord.filter(itemIDs.contains(Column("itemID")))
            if let groupID {
                request = ActionRecord.filter(itemIDs.contains(Column("itemID")) || Column("groupID") == groupID)
            }
            return Set(try request.fetchAll(db).map { $0.title.lowercased() })
        }
    }

    /// Checks an action off (or back on). Returns what that finished, if anything.
    @discardableResult
    public func setDone(_ done: Bool, forAction id: String, now: Date = Date()) async throws -> ActionCompletion {
        try await database.writer.write { db in
            guard var action = try ActionRecord.fetchOne(db, key: id) else { return ActionCompletion() }
            action.status = done ? .done : .open
            action.completedAt = done ? now : nil
            try action.update(db)
            guard done else { return ActionCompletion() }
            var completion = ActionCompletion()
            if let itemID = action.itemID, try Self.openCount(db, column: "itemID", id: itemID) == 0,
               let item = try ItemRecord.fetchOne(db, key: itemID), item.status != .done {
                completion.finishedItemID = itemID
            }
            if let groupID = action.groupID, try Self.openCount(db, column: "groupID", id: groupID) == 0,
               let group = try GroupRecord.fetchOne(db, key: groupID), group.status != .done {
                completion.finishedGroupID = groupID
            }
            return completion
        }
    }

    public func update(_ id: String, title: String, dueAt: Date?) async throws {
        try await database.writer.write { db in
            guard var action = try ActionRecord.fetchOne(db, key: id) else { return }
            action.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            action.dueAt = dueAt
            // A reminder set for a time moves with it; one whose date is cleared is no reminder.
            if action.remindAt != nil { action.remindAt = dueAt }
            try action.update(db)
        }
    }

    public func delete(_ id: String) async throws {
        _ = try await database.writer.write { db in try ActionRecord.deleteOne(db, key: id) }
    }

    /// Live open actions across the library, earliest due first, with their item or group.
    public func nextActions() -> AsyncThrowingStream<[ActionContext], any Error> {
        database.observe { db in try Self.fetchOpenActions(db) }
    }

    /// Open actions with their item or group, earliest due first (for Moments).
    public func openActions() async throws -> [ActionContext] {
        try await database.writer.read { db in try Self.fetchOpenActions(db) }
    }

    static func fetchOpenActions(_ db: Database) throws -> [ActionContext] {
        let actions = try ActionRecord
            .filter(Column("status") == ActionStatus.open.rawValue)
            .fetchAll(db)
            .sorted(by: ActionRecord.displayOrder)
        let items = try ItemRecord.fetchAll(db, keys: Array(Set(actions.compactMap(\.itemID))))
        let groups = try GroupRecord.fetchAll(db, keys: Array(Set(actions.compactMap(\.groupID))))
        let itemsByID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let groupsByID = Dictionary(groups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return actions.compactMap { action in
            let item = action.itemID.flatMap { itemsByID[$0] }
            let group = action.groupID.flatMap { groupsByID[$0] }
            // Actions of trashed items and done groups drop out of the list.
            if item?.status == .trashed || group?.status == .done { return nil }
            let card = item?.card
            return ActionContext(
                action: action, itemTitle: item?.displayTitle,
                groupTitle: group?.displayTitle, groupEmoji: group?.emoji, itemIsDone: item?.status == .done,
                itemStyle: card?.style, itemFigure: card?.style == .product ? card?.figure : nil
            )
        }
    }

    static func openCount(_ db: Database, column: String, id: String) throws -> Int {
        try ActionRecord
            .filter(Column(column) == id && Column("status") == ActionStatus.open.rawValue)
            .fetchCount(db)
    }
}

extension ActionRecord {
    /// An open reminder the person set for a time ("Read it" tonight at 20:00), not a
    /// due day: it rings at that time.
    public var isTimedReminder: Bool {
        status == .open && remindAt != nil
    }
}

extension ReadReminder {
    /// What the reminder action says; its item names what to read.
    public static var actionTitle: String { String(localized: "Read it") }

    /// What a reminder for an item that isn't one to read says.
    public static var returnTitle: String { String(localized: "Come back to it") }

    /// Words that only say to come back to the item: in this language, or in English
    /// (a reminder set before the device's language changed).
    public static func isBareTitle(_ title: String) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return [actionTitle, returnTitle, "Read it", "Come back to it"].contains(trimmed)
    }
}
