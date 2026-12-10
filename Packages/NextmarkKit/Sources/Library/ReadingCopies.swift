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

/// What making or refreshing an article's reading copy did (Docs/release_1.1.0.md §5.13).
public enum ReadingCopyOutcome: Sendable, Equatable {
    /// A first copy.
    case made
    /// A new copy in place of the old: the article changed.
    case updated
    /// The article is as it was.
    case unchanged
    /// The page isn't one to make the copy from now (a sign-in or error page): the copy stays.
    case kept
    /// Not an article to read: no copy.
    case none
    /// The page couldn't be read now (offline, a server error).
    case failed
}

extension ItemRecord {
    /// Whether the item is an article to keep a reading copy of (Docs/release_1.1.0.md
    /// §5.13): a web page saved as a link, not a product, a video, a place, a show or a
    /// trip, on a site of articles. Or a PDF's link, whatever it is (a paper, a ticket):
    /// the PDF is kept to read offline.
    public var wantsReadingCopy: Bool {
        guard kind == .link, let url = canonicalURL.flatMap({ URL(string: $0) }) else { return false }
        if PDFLink.isPDF(url) { return true }
        guard ReadingCopy.canKeep(url) else { return false }
        if let kind = semanticKind ?? structuredKind,
           [.product, .video, .place, .event, .ticket, .travel, .receipt, .person].contains(kind) {
            return false
        }
        return saveType == .article || saveType == .link
    }
}

extension AttachmentRecord {
    /// An item's reading copy (`reader/index.html`). Kept on this device only: the
    /// copy is many files, made again where it's wanted (iCloud copies come with O7).
    /// A PDF's link keeps its PDF under the same record (`reader/document.pdf`).
    public static func readingCopy(itemID: String, byteSize: Int64?, isPDF: Bool = false) -> AttachmentRecord {
        AttachmentRecord(
            id: "\(itemID)-reader", itemID: itemID, role: .archive,
            fileName: isPDF ? "\(ReadingCopy.directoryName)/\(ReadingCopy.pdfName)" : ReadingCopy.attachmentFileName,
            contentType: isPDF ? "com.adobe.pdf" : "public.html", byteSize: byteSize, syncPolicy: .never
        )
    }

    /// An item's reading copy packed as one file (`reader.pack`), kept in iCloud with
    /// original files (Pro, Sync Original Files on; O7): every device has the article,
    /// even once it's gone from the web.
    public static func readingCopyPack(itemID: String, byteSize: Int64?) -> AttachmentRecord {
        AttachmentRecord(
            id: "\(itemID)-readerpack", itemID: itemID, role: .archive, fileName: ReadingCopy.packName,
            contentType: "public.data", byteSize: byteSize, syncPolicy: .ifEnabled
        )
    }
}

extension ItemRepository {
    /// Records the reading copy made in the item's folder.
    public func saveReadingCopy(forItem itemID: String, byteSize: Int64, isPDF: Bool = false) async throws {
        try await database.writer.write { db in
            guard try ItemRecord.exists(db, key: itemID) else { return }
            try AttachmentRecord.readingCopy(itemID: itemID, byteSize: byteSize, isPDF: isPDF).upsert(db)
        }
    }

    /// Live: the size of the item's reading copy as last made, nil without one. The item
    /// itself doesn't change when its copy is made: its screen watches this.
    public func observeReadingCopy(forItem itemID: String) -> AsyncThrowingStream<Int64?, any Error> {
        let id = AttachmentRecord.readingCopy(itemID: itemID, byteSize: nil).id
        return database.observe { db in
            try Int64.fetchOne(db, sql: "SELECT COALESCE(byteSize, 0) FROM attachment WHERE id = ?", arguments: [id])
        }
    }

    /// Records the copy's pack, made for iCloud.
    public func saveReadingCopyPack(forItem itemID: String, byteSize: Int64) async throws {
        try await database.writer.write { db in
            guard try ItemRecord.exists(db, key: itemID) else { return }
            try AttachmentRecord.readingCopyPack(itemID: itemID, byteSize: byteSize).upsert(db)
        }
    }

    /// Links with a reading copy somewhere (this device or another, or iCloud), saved or
    /// opened since `since`, with nothing queued: the copies to keep current (O5).
    /// Newest first, a page at a time; whether the copy is on this device and when it was
    /// last checked are in its folder.
    public func linksWithReadingCopies(activeSince since: Date, offset: Int, limit: Int) async throws -> [ItemRecord] {
        try await database.writer.read { db in
            try ItemRecord.fetchAll(
                db,
                sql: """
                    SELECT * FROM item
                    WHERE kind = ? AND status <> 'trashed' AND (createdAt > ? OR lastOpenedAt > ?)
                      AND EXISTS (SELECT 1 FROM attachment WHERE attachment.itemID = item.id AND attachment.role = ?)
                      AND NOT EXISTS (SELECT 1 FROM job WHERE job.itemID = item.id)
                    ORDER BY createdAt DESC
                    LIMIT ? OFFSET ?
                    """,
                arguments: [ItemKind.link.rawValue, since, since, AttachmentRole.archive.rawValue, limit, offset]
            )
        }
    }

    /// Links whose page was read, with nothing queued and no copy that couldn't be made:
    /// those saved before reading copies (1.1.0), or on another device, may lack one
    /// here. Newest first, a page at a time; whether each is an article without a copy
    /// on this device is for the caller (the files aren't in the database).
    public func linksForReadingCopies(savedAfter: Date = .distantPast, offset: Int, limit: Int) async throws -> [ItemRecord] {
        try await database.writer.read { db in
            try ItemRecord.fetchAll(
                db,
                sql: """
                    SELECT * FROM item
                    WHERE kind = ? AND extractVersion > 0 AND status <> 'trashed' AND createdAt > ?
                      AND NOT EXISTS (SELECT 1 FROM job WHERE job.itemID = item.id)
                      AND \(LibraryDatabase.notSkipped(.readingCopy, column: "item.id"))
                    ORDER BY createdAt DESC
                    LIMIT ? OFFSET ?
                    """,
                arguments: [ItemKind.link.rawValue, savedAfter, LibraryDatabase.osVersion, limit, offset]
            )
        }
    }
}
