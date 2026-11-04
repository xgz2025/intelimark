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

/// A PDF got in the built-in browser, signed in (a ticket's): kept as the item's file,
/// the sign-in no longer asked for, and the item read again from it.
struct DocumentAttachTests {
    let now = Date(timeIntervalSince1970: 1_791_000_000)
    let database: LibraryDatabase
    let items: ItemRepository
    let directory = FileManager.default.temporaryDirectory.appending(path: "DocumentAttach-\(UUID().uuidString)")
    let pdf = Data("%PDF-1.7\n%…".utf8)

    init() throws {
        database = try LibraryDatabase.inMemory()
        items = ItemRepository(database: database)
    }

    func ticket() async throws -> String {
        var item = ItemRecord(
            envelope: CaptureEnvelope(
                id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://tickets.example/2026-10-27-rmPWYm9Nt.pdf")
            ),
            now: now
        )
        var fields = TypedFields()
        fields.pdfNeedsSignIn = true
        item.typedFields = fields
        let record = item
        try await database.writer.write { db in
            try record.insert(db)
            // The item's first reading is done.
            try JobRecord.filter(Column("itemID") == record.id).deleteAll(db)
        }
        return item.id
    }

    @Test func thePDFIsKeptAndTheItemReadAgain() async throws {
        let id = try await ticket()
        #expect(try #require(try await items.item(id: id)).card.pdfNeedsSignIn)

        try await items.attachPDF(pdf, named: "2026-10-27-rmPWYm9Nt.pdf", forItem: id, itemsDirectory: directory, now: now)

        let item = try #require(try await items.item(id: id))
        #expect(!item.card.pdfNeedsSignIn)
        #expect(item.canonicalURL == "https://tickets.example/2026-10-27-rmPWYm9Nt.pdf")
        let attachments = try await items.attachments(forItem: id)
        #expect(attachments.map(\.role) == [.original])
        #expect(attachments.first?.id == "\(id)-00")
        #expect(attachments.first?.contentType == "com.adobe.pdf")
        let file = directory.appending(path: id).appending(path: "2026-10-27-rmPWYm9Nt.pdf")
        #expect(try Data(contentsOf: file) == pdf)
        let jobs = try await database.writer.read { db in try JobRecord.filter(Column("itemID") == id).fetchAll(db) }
        #expect(jobs.map(\.stage) == [.extract])

        // Got again: the same file, not a second one, and one reading queued.
        try await items.attachPDF(pdf, named: "2026-10-27-rmPWYm9Nt.pdf", forItem: id, itemsDirectory: directory, now: now)
        #expect(try await items.attachments(forItem: id).count == 1)
        let again = try await database.writer.read { db in try JobRecord.filter(Column("itemID") == id).fetchCount(db) }
        #expect(again == 1)
    }

    @Test func somethingElseThanAPDFIsNotKept() async throws {
        let id = try await ticket()
        await #expect(throws: (any Error).self) {
            try await items.attachPDF(Data("<html>Sign in</html>".utf8), named: "x.pdf", forItem: id, itemsDirectory: directory, now: now)
        }
        #expect(try await items.attachments(forItem: id).isEmpty)
        #expect(try #require(try await items.item(id: id)).card.pdfNeedsSignIn)
    }

    @Test func aFileNameIsMadeSafe() {
        #expect(ItemRepository.pdfFileName("2026-10-27-rmPWYm9Nt.pdf") == "2026-10-27-rmPWYm9Nt.pdf")
        #expect(ItemRepository.pdfFileName("ticket") == "ticket.pdf")
        #expect(ItemRepository.pdfFileName("../a/b:c.PDF") == "-a-b-c.PDF")
        #expect(ItemRepository.pdfFileName(nil) == "Document.pdf")
        #expect(ItemRepository.pdfFileName("  ") == "Document.pdf")
    }
}
