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
import UniformTypeIdentifiers
import Model
import Capture
@testable import Library

/// A book scan is one item: its PDF to see, and its pages as read, kept beside it as the
/// item's transcript rather than a second file.
struct BookScanIngestTests {
    let database: LibraryDatabase
    let store: EnvelopeStore
    let ingestor: Ingestor

    init() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "BookScanIngestTests-\(UUID().uuidString)")
        database = try LibraryDatabase.inMemory()
        store = EnvelopeStore(inboxURL: root.appending(path: "Inbox"))
        ingestor = Ingestor(store: store, database: database, itemsDirectory: root.appending(path: "Items"))
    }

    @Test func aScansReadingIsItsTranscript() async throws {
        let id = ULID()
        let pdf = try store.addPayload(Data("%PDF-1.4".utf8), fileName: "0-Thinking · p. 42.pdf", contentType: .pdf, for: id)
        let transcript = BookTranscript(pages: [BookTranscript.Page(number: "42", text: ["The mind"], lines: [])])
        let pages = try store.addPayload(try transcript.encoded(), fileName: "1-pages.json", contentType: .json, for: id)
        try store.commit(CaptureEnvelope(
            id: id, device: "d", surface: .inApp, payloadFiles: [pdf, pages], userTitle: "Thinking · p. 42"
        ))
        #expect(try await ingestor.ingestPending() == [id.rawValue])

        let items = try await database.writer.read { db in try ItemRecord.fetchAll(db) }
        #expect(items.count == 1)
        #expect(items.first?.kind == .pdf)
        let attachments = try await ItemRepository(database: database).attachments(forItem: id.rawValue)
        #expect(attachments.map(\.role) == [.original, .transcript])
        #expect(attachments.map(\.fileName) == ["0-Thinking · p. 42.pdf", "1-pages.json"])
    }

    /// A JSON file shared on its own is the file itself.
    @Test func aJSONFileAloneIsAFile() async throws {
        let id = ULID()
        let file = try store.addPayload(Data("{}".utf8), fileName: "0-pages.json", contentType: .json, for: id)
        try store.commit(CaptureEnvelope(id: id, device: "d", surface: .shareSheet, payloadFiles: [file]))
        try await ingestor.ingestPending()
        let attachments = try await ItemRepository(database: database).attachments(forItem: id.rawValue)
        #expect(attachments.map(\.role) == [.original])
    }
}
