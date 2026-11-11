//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

#if canImport(UniformTypeIdentifiers)
import Foundation
import Testing
import Model
@testable import Capture

@MainActor
struct ShareItemLoaderTests {
    /// Safari's page, its script's results missing (a page too big to read in time), its
    /// title shared and its link only in the item's words: saved with its link.
    @Test func aPagesLinkInTheItemsWordsIsKept() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let item = NSExtensionItem()
        item.attributedTitle = NSAttributedString(string: "Wool Coat – Shop")
        item.attributedContentText = NSAttributedString(string: "https://shop.example.com/coat")
        let content = await ShareItemLoader.load(inputItems: [item], payloadDirectory: directory)
        #expect(content.url == URL(string: "https://shop.example.com/coat"))
        #expect(content.title == "Wool Coat – Shop")

        // Words with no link stay words.
        let words = NSExtensionItem()
        words.attributedTitle = NSAttributedString(string: "A note")
        words.attributedContentText = NSAttributedString(string: "Read the second chapter later")
        let note = await ShareItemLoader.load(inputItems: [words], payloadDirectory: directory)
        #expect(note.url == nil)
        #expect(note.text == "Read the second chapter later")
    }
}
#endif
