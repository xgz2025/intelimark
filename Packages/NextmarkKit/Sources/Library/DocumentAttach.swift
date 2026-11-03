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
    /// The PDF a link leads to, got by the person in the built-in browser (signed in, or
    /// with the code the site asked for): kept as the item's file, and the item read again
    /// from it (a ticket becomes a trip). The link stays the item's.
    public func attachPDF(_ data: Data, named name: String?, forItem id: String, itemsDirectory: URL, now: Date = Date()) async throws {
        guard data.starts(with: Self.pdfSignature) else { throw CocoaError(.fileReadCorruptFile) }
        let fileName = Self.pdfFileName(name)
        let directory = itemsDirectory.appending(path: id, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: fileName)
        try data.write(to: file, options: .atomic)
        let attached = try await database.writer.write { db -> Bool in
            guard var item = try ItemRecord.fetchOne(db, key: id) else { return false }
            let attachments = try AttachmentRecord.filter(Column("itemID") == id).fetchAll(db)
            if !attachments.contains(where: { $0.role == .original && $0.fileName == fileName }) {
                // After the item's own (`<item>-00`, …), not over one.
                let used = attachments.compactMap { $0.id.split(separator: "-").last.flatMap { Int($0) } }
                try AttachmentRecord(
                    itemID: id, index: (used.max() ?? -1) + 1, role: .original, fileName: fileName,
                    contentType: "com.adobe.pdf", byteSize: Int64(data.count), syncPolicy: .ifEnabled
                ).insert(db)
            }
            item.typedFields?.pdfNeedsSignIn = nil
            item.updatedAt = now
            try item.update(db)
            let pending = try JobRecord
                .filter(Column("itemID") == id && Column("stage") == PipelineStage.extract.rawValue)
                .fetchCount(db)
            if pending == 0 {
                var job = JobRecord(itemID: id, stage: .extract, notBefore: now)
                try job.insert(db)
            }
            return true
        }
        // Deleted meanwhile: nothing to keep it for.
        if !attached { try? FileManager.default.removeItem(at: file) }
    }

    /// "%PDF".
    static let pdfSignature = Data([0x25, 0x50, 0x44, 0x46])

    /// A file name for it, from the site's own or the link's ("2026-10-27-rmPWYm9Nt.pdf").
    static func pdfFileName(_ name: String?) -> String {
        let cleaned = (name ?? "")
            .components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.newlines).union(.controlCharacters))
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".")))
        let base = cleaned.isEmpty ? "Document" : String(cleaned.prefix(120))
        return base.lowercased().hasSuffix(".pdf") ? base : base + ".pdf"
    }
}
