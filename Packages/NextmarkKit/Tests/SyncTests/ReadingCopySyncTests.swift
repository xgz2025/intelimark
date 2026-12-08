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
@testable import Sync

/// An article's copy arriving from iCloud, packed (Docs/release_1.1.0.md §5.13, O7).
struct ReadingCopySyncTests {
    static func copy(in item: URL, words: String, madeAt: Date) throws {
        let directory = ReadingCopy.directory(inItemDirectory: item)
        try FileManager.default.createDirectory(at: directory.appending(path: ReadingCopy.imagesName), withIntermediateDirectories: true)
        try Data("<p>\(words)</p>".utf8).write(to: directory.appending(path: ReadingCopy.documentName))
        try ReadingCopy(sourceURL: URL(string: "https://example.com/a")!, madeAt: madeAt, wordCount: 1, imageCount: 0, byteSize: 10)
            .save(inItemDirectory: item)
    }

    static func page(in item: URL) throws -> String {
        try String(contentsOf: try #require(ReadingCopy.document(inItemDirectory: item)), encoding: .utf8)
    }

    @Test func aCopyFromAnotherDeviceIsUnpackedWhereNewer() throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let sender = root.appending(path: "sender/item")
        try Self.copy(in: sender, words: "Updated words", madeAt: Date(timeIntervalSince1970: 2_000))
        try ReadingCopyPack.pack(itemDirectory: sender)
        let asset = sender.appending(path: ReadingCopy.packName)

        // No copy here yet: the one that came is the copy.
        let fresh = root.appending(path: "fresh/item")
        SyncStore.placeReadingCopy(asset, at: fresh.appending(path: ReadingCopy.packName))
        #expect(try Self.page(in: fresh).contains("Updated words"))

        // An older copy here gives way; a newer one stays.
        let older = root.appending(path: "older/item")
        try Self.copy(in: older, words: "Old words", madeAt: Date(timeIntervalSince1970: 1_000))
        SyncStore.placeReadingCopy(asset, at: older.appending(path: ReadingCopy.packName))
        #expect(try Self.page(in: older).contains("Updated words"))

        let newer = root.appending(path: "newer/item")
        try Self.copy(in: newer, words: "Newer words", madeAt: Date(timeIntervalSince1970: 3_000))
        SyncStore.placeReadingCopy(asset, at: newer.appending(path: ReadingCopy.packName))
        #expect(try Self.page(in: newer).contains("Newer words"))
        // Its pack is kept beside it either way, the asset iCloud holds.
        #expect(FileManager.default.fileExists(atPath: newer.appending(path: ReadingCopy.packName).path(percentEncoded: false)))
    }
}
