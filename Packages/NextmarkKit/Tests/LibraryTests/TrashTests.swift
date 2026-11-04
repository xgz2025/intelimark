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
@testable import Library

struct TrashTests {
    let now = Date(timeIntervalSince1970: 1_791_000_000)
    let database: LibraryDatabase
    let repository: ItemRepository
    let itemsDirectory = FileManager.default.temporaryDirectory.appending(path: "TrashTests-\(UUID().uuidString)")

    init() throws {
        database = try LibraryDatabase.inMemory()
        repository = ItemRepository(database: database)
    }

    private func screenshot(_ assetID: String, takenAt: Date) -> ImportedScreenshot {
        ImportedScreenshot(assetID: assetID, data: Data("png".utf8), contentType: "public.png", takenAt: takenAt)
    }

    private func importScreenshots(_ assetIDs: [String]) async throws -> [String] {
        let importer = ScreenshotImporter(database: database, itemsDirectory: itemsDirectory, device: "phone")
        return try await importer.importScreenshots(
            assetIDs.map { screenshot($0, takenAt: now) }, recentSince: now, now: now
        )
    }

    @Test func severalItemsChangeAtOnce() async throws {
        let ids = try await importScreenshots(["a", "b", "c"])
        try await repository.setStatus(.done, forItems: [ids[0], ids[1]], now: now)
        #expect(try await repository.item(id: ids[0])?.status == .done)
        #expect(try await repository.item(id: ids[1])?.status == .done)
        #expect(try await repository.item(id: ids[2])?.status != .done)
    }

    @Test func showsAndTripsMoveToDoneTheMorningAfter() async throws {
        func show(_ title: String, startingAt start: Date) -> ItemRecord {
            var item = ItemRecord(envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, title: title), now: now)
            item.typedFields = TypedFields(ticket: TicketFields(name: title, startDate: start))
            item.dates = item.typedFields?.structuredDates ?? []
            return item
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let today = calendar.startOfDay(for: now)
        let last = show("Last night", startingAt: today.addingTimeInterval(-4 * 3600))
        let tonight = show("Tonight", startingAt: today.addingTimeInterval(20 * 3600))
        let ticket = show("Last week, still has an action", startingAt: today.addingTimeInterval(-7 * 86_400))
        try await database.writer.write { db in
            try last.insert(db)
            try tonight.insert(db)
            try ticket.insert(db)
        }
        _ = try await ActionRepository(database: database).add(title: "Claim the refund", itemID: ticket.id)

        let finished = try await repository.finishPastShowsAndTrips(now: now, calendar: calendar)
        #expect(Set(finished.keys) == [last.id])
        #expect(try await repository.item(id: last.id)?.status == .done)
        #expect(try await repository.item(id: tonight.id)?.status == .inbox)
        #expect(try await repository.item(id: ticket.id)?.status == .inbox)
    }

    /// What reminders are no longer for: a trashed item and its actions, and an item
    /// marked Done and the reminders set for it (not its other actions, still to do).
    @Test func trashedAndDoneItemsNameWhatRemindersAreNoLongerFor() async throws {
        let ids = try await importScreenshots(["a", "b", "c"])
        let actions = ActionRepository(database: database)
        let later = now.addingTimeInterval(3600)
        let trashedReminder = try await actions.remind(itemID: ids[0], at: later, now: now)
        let doneReminder = try await actions.remind(itemID: ids[1], at: later, now: now)
        let doneTask = try await actions.add(title: "Claim the refund", dueAt: later, itemID: ids[1], now: now)
        let kept = try await actions.remind(itemID: ids[2], at: later, now: now)
        #expect(try await actions.timedReminderCount(now: now) == 3)
        try await repository.setStatus(.trashed, forItem: ids[0], now: now)
        try await repository.setStatus(.done, forItem: ids[1], now: now)

        var targets = repository.finishedReminderTargets().makeAsyncIterator()
        let finished = try #require(try await targets.next())
        #expect(finished == [ids[0], trashedReminder, ids[1], doneReminder])
        #expect(!finished.contains(doneTask) && !finished.contains(kept))
        // Free's one reminder: only the one that still rings counts.
        #expect(try await actions.timedReminderCount(now: now) == 1)
        let open = try await actions.openActions()
        #expect(Set(open.map(\.action.id)) == [doneReminder, doneTask, kept])
        #expect(open.first { $0.action.id == doneReminder }?.itemIsDone == true)
        #expect(open.first { $0.action.id == kept }?.itemIsDone == false)
    }

    @Test func restoreBringsAnItemBack() async throws {
        let ids = try await importScreenshots(["a"])
        try await repository.setStatus(.trashed, forItem: ids[0], now: now)
        try await repository.restore(ids, now: now)
        #expect(try await repository.item(id: ids[0])?.status == .active)
    }

    @Test func deletingForGoodRemovesTheRowAndItsFiles() async throws {
        let ids = try await importScreenshots(["a", "b"])
        let folder = itemsDirectory.appending(path: ids[0], directoryHint: .isDirectory)
        #expect(FileManager.default.fileExists(atPath: folder.path()))

        try await repository.setStatus(.trashed, forItem: ids[0], now: now)
        let deleted = try await repository.emptyTrash(itemsDirectory: itemsDirectory)

        #expect(deleted == 1)
        #expect(try await repository.item(id: ids[0]) == nil)
        #expect(try await repository.item(id: ids[1]) != nil)
        #expect(!FileManager.default.fileExists(atPath: folder.path()))
    }

    @Test func aDeletedScreenshotIsNotImportedAgain() async throws {
        let ids = try await importScreenshots(["a"])
        try await repository.deletePermanently(ids, itemsDirectory: itemsDirectory)

        let importer = ScreenshotImporter(database: database, itemsDirectory: itemsDirectory, device: "phone")
        #expect(try await importer.importedAssetIDs().contains("a"))
        #expect(try await importScreenshots(["a"]).isEmpty)
    }

    @Test func purgeDeletesOnlyItemsTrashedLongAgo() async throws {
        let ids = try await importScreenshots(["old", "new"])
        try await repository.setStatus(.trashed, forItem: ids[0], now: now.addingTimeInterval(-31 * 86_400))
        try await repository.setStatus(.trashed, forItem: ids[1], now: now.addingTimeInterval(-29 * 86_400))

        let purged = try await repository.purgeTrash(itemsDirectory: itemsDirectory, now: now)

        #expect(purged == 1)
        #expect(try await repository.item(id: ids[0]) == nil)
        #expect(try await repository.item(id: ids[1])?.status == .trashed)
    }
}

struct DatabaseLocationTests {
    @Test func aLegacyLibraryMovesWithItsLog() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "DatabaseLocationTests-\(UUID().uuidString)")
        let legacy = root.appending(path: "Group/Database/library.sqlite")
        let current = root.appending(path: "App/Database/library.sqlite")
        try FileManager.default.createDirectory(at: legacy.deletingLastPathComponent(), withIntermediateDirectories: true)
        _ = try LibraryDatabase.onDisk(at: legacy)

        #expect(LibraryDatabase.moveLegacyDatabase(from: legacy, to: current) == current)

        #expect(!FileManager.default.fileExists(atPath: legacy.path(percentEncoded: false)))
        #expect(FileManager.default.fileExists(atPath: current.path(percentEncoded: false)))
        _ = try LibraryDatabase.onDisk(at: current)
        // Nothing to move the second time.
        #expect(LibraryDatabase.moveLegacyDatabase(from: legacy, to: current) == current)
        #expect(FileManager.default.fileExists(atPath: current.path(percentEncoded: false)))
    }

    @Test func aLibraryThatCantMoveStaysWhereItIs() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appending(path: "DatabaseLocationTests-\(UUID().uuidString)")
        let legacy = root.appending(path: "Group/library.sqlite")
        let current = root.appending(path: "App/library.sqlite")
        try fileManager.createDirectory(at: legacy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: current.deletingLastPathComponent(), withIntermediateDirectories: true)
        for path in [legacy.path(percentEncoded: false), legacy.path(percentEncoded: false) + "-wal",
                     legacy.path(percentEncoded: false) + "-shm", current.path(percentEncoded: false) + "-shm"] {
            #expect(fileManager.createFile(atPath: path, contents: Data("x".utf8)))
        }

        // The log moves, the shared memory file can't (one is already there): all goes back.
        #expect(LibraryDatabase.moveLegacyDatabase(from: legacy, to: current) == legacy)
        #expect(fileManager.fileExists(atPath: legacy.path(percentEncoded: false)))
        #expect(fileManager.fileExists(atPath: legacy.path(percentEncoded: false) + "-wal"))
        #expect(!fileManager.fileExists(atPath: current.path(percentEncoded: false)))
        #expect(!fileManager.fileExists(atPath: current.path(percentEncoded: false) + "-wal"))
    }
}
