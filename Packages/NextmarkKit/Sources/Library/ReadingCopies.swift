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

extension ItemRecord {
    /// Whether the item is an article to keep a reading copy of (Docs/release_1.1.0.md
    /// §5.13): a web page saved as a link, not a product, a video, a place, a show or a
    /// trip, on a site of articles.
    public var wantsReadingCopy: Bool {
        guard kind == .link, let url = canonicalURL.flatMap({ URL(string: $0) }), ReadingCopy.canKeep(url) else { return false }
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
    public static func readingCopy(itemID: String, byteSize: Int64?) -> AttachmentRecord {
        AttachmentRecord(
            id: "\(itemID)-reader", itemID: itemID, role: .archive, fileName: ReadingCopy.attachmentFileName,
            contentType: "public.html", byteSize: byteSize, syncPolicy: .never
        )
    }
}

extension ItemRepository {
    /// Records the reading copy made in the item's folder.
    public func saveReadingCopy(forItem itemID: String, byteSize: Int64) async throws {
        try await database.writer.write { db in
            guard try ItemRecord.exists(db, key: itemID) else { return }
            try AttachmentRecord.readingCopy(itemID: itemID, byteSize: byteSize).upsert(db)
        }
    }

    /// Links whose page was read, with nothing queued and no copy that couldn't be made:
    /// those saved before reading copies (1.1.0), or on another device, may lack one
    /// here. Newest first, a page at a time; whether each is an article without a copy
    /// on this device is for the caller (the files aren't in the database).
    public func linksForReadingCopies(offset: Int, limit: Int) async throws -> [ItemRecord] {
        try await database.writer.read { db in
            try ItemRecord.fetchAll(
                db,
                sql: """
                    SELECT * FROM item
                    WHERE kind = ? AND extractVersion > 0 AND status <> 'trashed'
                      AND NOT EXISTS (SELECT 1 FROM job WHERE job.itemID = item.id)
                      AND \(LibraryDatabase.notSkipped(.readingCopy, column: "item.id"))
                    ORDER BY createdAt DESC
                    LIMIT ? OFFSET ?
                    """,
                arguments: [ItemKind.link.rawValue, LibraryDatabase.osVersion, limit, offset]
            )
        }
    }
}
