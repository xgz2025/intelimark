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
import UniformTypeIdentifiers
import os
import GRDB
import Model
import Capture

/// Moves committed captures from the Inbox into the library and queues enrichment.
/// Idempotent: the item ID is the envelope ID, so a crash mid-way just re-ingests.
/// A save that was already in the library, saved again: the person is told, and
/// the one they have is brought back to Later rather than a second made.
public struct AlreadySaved: Sendable, Equatable {
    public var itemID: String
    public var title: String
    public var savedAt: Date
    /// A product: saving it again reads its price again.
    public var isProduct: Bool
}

public struct Ingestor: Sendable {
    public let store: EnvelopeStore
    public let database: LibraryDatabase
    public let itemsDirectory: URL

    public init(store: EnvelopeStore, database: LibraryDatabase, itemsDirectory: URL) {
        self.store = store
        self.database = database
        self.itemsDirectory = itemsDirectory
    }

    static let logger = Logger(subsystem: "com.veloworkspaces.nextmark", category: "ingest")

    /// Ingests every committed capture, oldest first. Returns the new item IDs.
    @discardableResult
    public func ingestPending(now: Date = Date()) async throws -> [String] {
        try await ingestPendingReportingFailures(now: now).ingested
    }

    /// Like `ingestPending`, and says which saves were already there and why the last
    /// capture that couldn't be added failed.
    public func ingestPendingReportingFailures(
        now: Date = Date()
    ) async throws -> (ingested: [String], alreadySaved: [AlreadySaved], lastFailure: (any Error)?) {
        var ingested: [String] = []
        var alreadySaved: [AlreadySaved] = []
        var lastFailure: (any Error)?
        for capture in try store.committedCaptures() {
            // One capture that fails (e.g. its files can't be moved) stays in the Inbox for
            // the next pass; it doesn't hold up the others.
            do {
                let result = try await ingest(capture, now: now)
                #if DEBUG && canImport(os)
                // Saved while Laterwise was in the background, it waits here for the app.
                DebugTiming.log("ingest", capture.envelope.url, after: capture.envelope.capturedAt, "after saving")
                #endif
                ingested.append(result.id)
                if let again = result.alreadySaved { alreadySaved.append(again) }
            } catch {
                Self.logger.error("Couldn't add capture \(capture.envelope.id.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
                lastFailure = error
            }
        }
        try store.collectGarbage(now: now)
        return (ingested, alreadySaved, lastFailure)
    }

    /// Saves still waiting in the Inbox after a pass: the ones that couldn't be added.
    /// Ones committed in the last minute are left out; they may simply have arrived
    /// during the pass.
    public func waitingCount(now: Date = Date()) -> Int {
        let captures = (try? store.committedCaptures()) ?? []
        return captures.filter { now.timeIntervalSince($0.envelope.id.date) > 60 }.count
    }

    /// Returns the ID of the item the capture became, or refreshed, and whether it was
    /// already saved.
    @discardableResult
    func ingest(_ capture: CommittedCapture, now: Date) async throws -> (id: String, alreadySaved: AlreadySaved?) {
        let envelope = Self.droppingCompanionData(of: capture.envelope)
        if let refreshed = try await refreshProduct(with: envelope, now: now) {
            try store.discard(envelope.id)
            let item = try await database.writer.read { db in try ItemRecord.fetchOne(db, key: refreshed) }
            // Only one the person saved before, not one saved twice in a row before being read.
            let again = item.flatMap { item in
                envelope.id.date.timeIntervalSince(item.createdAt) > 60
                    ? AlreadySaved(itemID: item.id, title: item.card.title, savedAt: item.createdAt, isProduct: true) : nil
            }
            return (refreshed, again)
        }
        if let existing = try await bringBack(savedAgain: envelope, now: now) {
            try store.discard(envelope.id)
            return (existing.itemID, existing)
        }
        var firstID: String?
        for part in Self.separateFiles(of: envelope) {
            let itemID = part.id.rawValue
            let attachments = try moveAttachments(part.payloadFiles, of: capture, itemID: itemID)
            let item = ItemRecord(envelope: part, now: now)
            try await database.writer.write { db in
                guard try ItemRecord.fetchOne(db, key: itemID) == nil else { return }
                try item.insert(db)
                for attachment in attachments {
                    try attachment.insert(db)
                }
                var job = JobRecord(itemID: itemID, stage: .extract, notBefore: now)
                try job.insert(db)
                // Saved into a group (a book's pages into the book's).
                if let groupID = part.userGroupID, try GroupRecord.exists(db, key: groupID) {
                    _ = try GroupRepository.addUserMembers([itemID], to: groupID, db: db, now: now)
                }
                // "Remind me to read it tonight": an action on the item, due then.
                if part.id == envelope.id, let remindAt = part.remindAt {
                    try ActionRecord(
                        title: ReadReminder.actionTitle, dueAt: remindAt, itemID: itemID, origin: .user, remindAt: remindAt, now: now
                    ).insert(db)
                }
            }
            firstID = firstID ?? itemID
        }
        try store.discard(envelope.id)
        return (firstID ?? envelope.id.rawValue, nil)
    }

    /// A link or a file saved again, with nothing new (no highlight, no note): the one
    /// already saved comes back to Later, with the new intent and reminder if any, and
    /// no second copy is made. Saved twice within a minute (before it was read) it's the
    /// same, said once.
    func bringBack(savedAgain envelope: CaptureEnvelope, now: Date) async throws -> AlreadySaved? {
        guard envelope.selection == nil, envelope.userNote == nil, envelope.surface != .screenshotImport else { return nil }
        let canonical = ItemRecord.canonicalLink(envelope.pageContext?.canonicalURL, of: envelope.url)
        let keys = Set([envelope.url, canonical].compactMap { Self.linkKey($0) })
        let file = envelope.url == nil && envelope.payloadFiles.count == 1 ? envelope.payloadFiles.first : nil
        guard !keys.isEmpty || file?.byteSize != nil else { return nil }
        return try await database.writer.write { db -> AlreadySaved? in
            var found: ItemRecord?
            if !keys.isEmpty, let host = keys.first?.split(separator: "/").first.map(String.init) {
                found = try ItemRecord
                    .filter(Column("status") != ItemStatus.trashed.rawValue && Column("status") != ItemStatus.log.rawValue)
                    .filter(Column("canonicalURL").like("%\(host)%"))
                    .fetchAll(db)
                    .first { item in
                        item.anchor == nil && Self.linkKey(item.canonicalURL.flatMap { URL(string: $0) }).map(keys.contains) == true
                    }
            } else if let file, let size = file.byteSize {
                let name = Self.originalName(file.fileName)
                let match = try AttachmentRecord
                    .filter(Column("role") == AttachmentRole.original.rawValue && Column("byteSize") == size)
                    .fetchAll(db)
                    .first { Self.originalName($0.fileName) == name }
                if let match {
                    found = try ItemRecord.fetchOne(db, key: match.itemID).flatMap { $0.status == .trashed ? nil : $0 }
                }
            }
            guard var item = found else { return nil }
            if item.status != .inbox && item.status != .active { item.status = .inbox }
            if let intent = envelope.userIntent { item.intent = intent }
            item.updatedAt = now
            try item.update(db)
            if let remindAt = envelope.remindAt {
                try ActionRecord(
                    title: ReadReminder.actionTitle, dueAt: remindAt, itemID: item.id, origin: .user, remindAt: remindAt, now: now
                ).insert(db)
            }
            return AlreadySaved(itemID: item.id, title: item.card.title, savedAt: item.createdAt, isProduct: false)
        }
    }

    static func linkKey(_ url: URL?) -> String? { SavedLinks.key(url) }

    /// A file's own name, without the number a capture puts before it ("0-report.pdf").
    static func originalName(_ fileName: String) -> String {
        guard let dash = fileName.firstIndex(of: "-"), fileName[..<dash].allSatisfy(\.isNumber), dash != fileName.startIndex else {
            return fileName
        }
        return String(fileName[fileName.index(after: dash)...])
    }

    /// A link shared with a file of no known kind: a shopping app's share (Taobao's)
    /// sends its link with data of its own, which nothing can open or preview. A file of
    /// a kind (the product's picture, a PDF, a Wallet pass, a calendar event) stays.
    static func droppingCompanionData(of envelope: CaptureEnvelope) -> CaptureEnvelope {
        guard envelope.url != nil, !envelope.payloadFiles.isEmpty else { return envelope }
        var kept = envelope
        kept.payloadFiles = envelope.payloadFiles.filter { file in
            guard let type = UTType(file.contentType) else { return true }
            return !type.isDynamic && ![UTType.data, .item, .content].contains(type)
        }
        return kept
    }

    /// Several photos or PDFs shared at once are one item each, as + › Photos makes them:
    /// each is read, previewed and sorted on its own. The first keeps the capture's ID,
    /// its words and its intent; the rest get IDs of their own.
    static func separateFiles(of envelope: CaptureEnvelope) -> [CaptureEnvelope] {
        let files = envelope.payloadFiles
        guard files.count > 1, envelope.url == nil, envelope.selection == nil,
              files.allSatisfy({ file in UTType(file.contentType).map { $0.conforms(to: .image) || $0.conforms(to: .pdf) } ?? false })
        else { return [envelope] }
        return files.enumerated().map { index, file in
            var part = envelope
            if index > 0 {
                part.id = ULID()
                part.title = nil
                part.text = nil
                part.userNote = nil
            }
            part.payloadFiles = [file]
            return part
        }
    }

    /// A product page saved again (Safari's Laterwise button, or Share) refreshes the
    /// product already saved, rather than making a second one: the page as the person
    /// sees it now is read again for its price (Docs/save_types.md). A highlight, a
    /// note or a file is a new save.
    func refreshProduct(with envelope: CaptureEnvelope, now: Date) async throws -> String? {
        guard envelope.selection == nil, envelope.userNote == nil, envelope.payloadFiles.isEmpty,
              envelope.surface != .screenshotImport
        else { return nil }
        // Only a link that names one product: a shop's home or search page is no match.
        let keys = Set([envelope.url, envelope.pageContext?.canonicalURL].compactMap { ProductURL.key($0) })
            .filter(ProductURL.namesOneProduct)
        guard !keys.isEmpty else { return nil }
        return try await database.writer.write { db -> String? in
            // Products, and links not read yet (saved twice before the first was read).
            let products = try ItemRecord
                .filter(Column("status") != ItemStatus.trashed.rawValue)
                .filter(Column("canonicalURL") != nil)
                .filter(Column("typedFields").like("%\"product\"%") || Column("extractVersion") == 0)
                .fetchAll(db)
            guard var item = products.first(where: { product in
                (product.saveType == .product || product.extractVersion == 0) && product.anchor == nil
                    && ProductURL.key(product.canonicalURL.flatMap { URL(string: $0) }).map(keys.contains) == true
            }) else { return nil }
            // Saved again: it's wanted again, so it's back in Later.
            if item.status != .inbox && item.status != .active { item.status = .inbox }
            // The page as seen now; without one (a shopping app's share), the page is
            // fetched again, with the price in the shared text to fall back on.
            item.pageContext = envelope.pageContext
            if let text = envelope.text, item.anchor == nil { item.text = text }
            if let intent = envelope.userIntent { item.intent = intent }
            item.updatedAt = now
            try item.update(db)
            let pending = try JobRecord.filter(Column("itemID") == item.id && Column("stage") == PipelineStage.extract.rawValue).fetchCount(db)
            if pending == 0 {
                var job = JobRecord(itemID: item.id, stage: .extract, notBefore: now)
                try job.insert(db)
            }
            return item.id
        }
    }

    private func moveAttachments(_ files: [PayloadFile], of capture: CommittedCapture, itemID: String) throws -> [AttachmentRecord] {
        guard !files.isEmpty else { return [] }
        let directory = itemsDirectory.appending(path: itemID, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        return try files.enumerated().map { index, file in
            let source = capture.payloadURL(for: file)
            let destination = directory.appending(path: file.fileName)
            let fileManager = FileManager.default
            if fileManager.fileExists(atPath: source.path(percentEncoded: false)),
               !fileManager.fileExists(atPath: destination.path(percentEncoded: false)) {
                try fileManager.moveItem(at: source, to: destination)
            }
            return AttachmentRecord(
                itemID: itemID,
                index: index,
                role: .original,
                fileName: file.fileName,
                contentType: file.contentType,
                byteSize: file.byteSize,
                syncPolicy: .ifEnabled
            )
        }
    }
}
