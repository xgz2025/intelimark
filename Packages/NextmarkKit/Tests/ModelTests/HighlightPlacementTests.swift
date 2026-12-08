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
@testable import Model

/// Highlights found again in an article's updated copy (Docs/release_1.1.0.md §5.13, O6).
struct HighlightPlacementTests {
    static let text = """
        The quick brown fox jumps over the lazy dog. Then it ran far away into the deep dark forest \
        where nobody could find it. The fox was happy there, and the dog slept on.
        """

    @Test func wordsWithTheSameWordsAroundAreFound() {
        let quote = TextQuote(exact: "ran far away", prefix: "Then it", suffix: "into the deep")
        #expect(HighlightRefinder.place(quote, in: Self.text) == .found)
    }

    @Test func wordsFoundOnceAreFoundWhateverTheWordsAround() {
        let quote = TextQuote(exact: "ran far away", prefix: "Later it", suffix: "toward the sea")
        #expect(HighlightRefinder.place(quote, in: Self.text) == .found)
        // Spaces and line breaks don't count, as on the page.
        #expect(HighlightRefinder.place(TextQuote(exact: "ran  far\naway"), in: Self.text) == .found)
    }

    @Test func wordsChangedALittleAreMoved() {
        let quote = TextQuote(exact: "Then it ran far away into the deep dark forrest where", prefix: "lazy dog.")
        guard case .moved(let moved) = HighlightRefinder.place(quote, in: Self.text) else {
            Issue.record("Not found as moved")
            return
        }
        #expect(moved.exact == "Then it ran far away into the deep dark forest where")
        #expect(moved.prefix?.hasSuffix("lazy dog.") == true)
        #expect(moved.suffix?.hasPrefix("nobody could") == true)
    }

    @Test func wordsTwiceWithoutTheirContextAreMovedToTheLikeliest() {
        let quote = TextQuote(exact: "fox", prefix: "The quick brown", suffix: "runs")
        guard case .moved(let moved) = HighlightRefinder.place(quote, in: Self.text) else {
            Issue.record("Not found as moved")
            return
        }
        #expect(moved.exact == "fox")
        #expect(moved.prefix?.hasSuffix("quick brown") == true)
        #expect(moved.suffix?.hasPrefix("jumps") == true)
    }

    @Test func wordsGoneAreNoLongerOnThePage() {
        #expect(HighlightRefinder.place(TextQuote(exact: "a paragraph that was taken out of the article"), in: Self.text) == .missing)
        // Changed too much to be the same words.
        #expect(HighlightRefinder.place(TextQuote(exact: "it ran far away into the deep forest"), in: Self.text) == .missing)
    }

    @Test func chineseIsFoundByItsCharacters() {
        let text = "今天我们去公园散步。公园里的花开得很漂亮，大家都很开心。"
        #expect(HighlightRefinder.place(TextQuote(exact: "公园里的花开得很漂亮"), in: text) == .found)
        guard case .moved(let moved) = HighlightRefinder.place(TextQuote(exact: "公园里的花开得真漂亮，大家都很开心"), in: text) else {
            Issue.record("Not found as moved")
            return
        }
        #expect(moved.exact == "公园里的花开得很漂亮，大家都很开心")
    }

    @Test func onlyThoseNotWhereTheyWereAreRecorded() {
        let placements = HighlightRefinder.placements(of: [
            "a": TextQuote(exact: "ran far away"),
            "b": TextQuote(exact: "nothing like this"),
        ], in: Self.text)
        #expect(placements == ["b": .missing])
        let copy = ReadingCopy(
            sourceURL: URL(string: "https://example.com")!, madeAt: Date(), wordCount: 10, imageCount: 0, byteSize: 1, placements: placements
        )
        #expect(copy.missingHighlights(among: ["a", "b", "c"]) == 1)
        #expect(copy.missingHighlights(among: ["a"]) == 0)
    }
}

/// A copy packed for iCloud, and unpacked on another device (O7).
struct ReadingCopyPackTests {
    static func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "ReadingCopyPackTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func makeCopy(in item: URL, words: String = "The article.", madeAt: Date = Date(timeIntervalSince1970: 1_000)) throws {
        let directory = ReadingCopy.directory(inItemDirectory: item)
        try FileManager.default.createDirectory(at: directory.appending(path: ReadingCopy.imagesName), withIntermediateDirectories: true)
        try Data("<html><body><p>\(words)</p></body></html>".utf8).write(to: directory.appending(path: ReadingCopy.documentName))
        try Data(repeating: 7, count: 5_000).write(to: directory.appending(path: "images/0.jpg"))
        let copy = ReadingCopy(sourceURL: URL(string: "https://example.com/a")!, madeAt: madeAt, wordCount: 2, imageCount: 1, byteSize: 5_100)
        try copy.save(inItemDirectory: item)
    }

    @Test func aPackUnpacksToTheSameCopy() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let item = root.appending(path: "one")
        try Self.makeCopy(in: item, words: String(repeating: "Words of the article. ", count: 200))
        let size = try ReadingCopyPack.pack(itemDirectory: item)
        #expect(size > 0)
        #expect(size < 5_000)

        let other = root.appending(path: "other")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        let copy = try ReadingCopyPack.unpack(item.appending(path: ReadingCopy.packName), into: other)
        #expect(copy.sourceURL.absoluteString == "https://example.com/a")
        let page = try String(contentsOf: try #require(ReadingCopy.document(inItemDirectory: other)), encoding: .utf8)
        #expect(page.contains("Words of the article."))
        let picture = try Data(contentsOf: ReadingCopy.directory(inItemDirectory: other).appending(path: "images/0.jpg"))
        #expect(picture == Data(repeating: 7, count: 5_000))
    }

    @Test func onlyTheCopysOwnFilesAreUnpacked() {
        #expect(ReadingCopyPack.isSafe("index.html"))
        #expect(ReadingCopyPack.isSafe("images/3.jpg"))
        #expect(!ReadingCopyPack.isSafe("../index.html"))
        #expect(!ReadingCopyPack.isSafe("images/../../x"))
        #expect(!ReadingCopyPack.isSafe("images/.hidden"))
        #expect(!ReadingCopyPack.isSafe("/etc/passwd"))
        #expect(!ReadingCopyPack.isSafe("images/a/b.jpg"))
    }

    @Test func notAPackIsRefused() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appending(path: ReadingCopy.packName)
        try (Data("not a pack".utf8) as NSData).compressed(using: .lzfse).write(to: file)
        #expect(throws: (any Error).self) { try ReadingCopyPack.unpack(file, into: root) }
        #expect(ReadingCopy.document(inItemDirectory: root) == nil)
    }

    @Test func theCopiesSizeAndRemovingThem() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try Self.makeCopy(in: root.appending(path: "one"))
        try Self.makeCopy(in: root.appending(path: "two"))
        try ReadingCopyPack.pack(itemDirectory: root.appending(path: "two"))
        try Data("photo".utf8).write(to: root.appending(path: "one/original.jpg"))
        #expect(ReadingCopyStorage.size(in: root) >= 10_000)

        #expect(ReadingCopyStorage.removeAll(in: root) == 2)
        #expect(ReadingCopyStorage.size(in: root) == 0)
        #expect(ReadingCopy.document(inItemDirectory: root.appending(path: "one")) == nil)
        #expect(!FileManager.default.fileExists(atPath: root.appending(path: "two/reader.pack").path(percentEncoded: false)))
        // The item's own files stay.
        #expect(FileManager.default.fileExists(atPath: root.appending(path: "one/original.jpg").path(percentEncoded: false)))
    }
}
