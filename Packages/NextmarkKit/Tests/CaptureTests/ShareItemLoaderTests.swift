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

    /// Safari's page script gave nothing and Safari sent only the page's title: known to be
    /// a page without its link, so that the share sheet looks for the page Safari showed,
    /// and never quietly saves the title as a note.
    @Test func aSafariPageSharedWithoutItsLinkIsKnownAsOne() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let title = "Using GMI Cloud in LlamaIndex - DEV Community"
        let item = NSExtensionItem()
        item.attributedContentText = NSAttributedString(string: title)
        let provider = NSItemProvider()
        // Called off the main thread, as Safari's providers are.
        provider.registerItem(forTypeIdentifier: "com.apple.property-list") { @Sendable completion, _, _ in
            completion?(nil, nil)
        }
        item.attachments = [provider]
        var content = await ShareItemLoader.load(inputItems: [item], payloadDirectory: directory)
        #expect(content.url == nil)
        #expect(content.safariGaveNoLink)
        #expect(content.text == title)

        // The page Safari showed, as its extension noted it: the page, by its link.
        let page = URL(string: "https://dev.to/himanshu_748/using-gmi-cloud-in-llamaindex-30o9")!
        content.usePage(RecentPage(url: page, title: title, summary: nil))
        #expect(content.url == page)
        #expect(content.text == nil)

        // A link shared as itself is no such page.
        let link = NSExtensionItem()
        link.attachments = [NSItemProvider(item: page as NSURL, typeIdentifier: "public.url")]
        #expect(await ShareItemLoader.load(inputItems: [link], payloadDirectory: directory).safariGaveNoLink == false)
    }

    /// Sephora's app: its link as an attachment, and the product's name, with the shade
    /// chosen, as the item's words. The words are kept: the link is the same for every shade.
    @Test func aShoppingAppsWordsBesideItsLinkAreKept() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let link = try #require(URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652"))
        let words = "Check out this product at Sephora.com - LANEIGE Lip Sleeping Mask – Intense Hydration Lip Treatment with Vitamin C - Berry"
        let item = NSExtensionItem()
        item.attributedContentText = NSAttributedString(string: words)
        item.attachments = [NSItemProvider(item: link as NSURL, typeIdentifier: "public.url")]
        let content = await ShareItemLoader.load(inputItems: [item], payloadDirectory: directory)
        #expect(content.url == link)
        #expect(content.text == words)

        // Words that are only the link add nothing.
        let bare = NSExtensionItem()
        bare.attributedContentText = NSAttributedString(string: link.absoluteString)
        bare.attachments = [NSItemProvider(item: link as NSURL, typeIdentifier: "public.url")]
        let linkOnly = await ShareItemLoader.load(inputItems: [bare], payloadDirectory: directory)
        #expect(linkOnly.url == link)
        #expect(linkOnly.text == nil)
    }

    /// Text given as a plain-text item that isn't read as a string object: still read.
    @Test func plainTextGivenAsDataIsRead() async throws {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: "public.utf8-plain-text", visibility: .all) { completion in
            completion(Data("LANEIGE Lip Sleeping Mask - Berry".utf8), nil)
            return nil
        }
        let text = await withCheckedContinuation { continuation in
            ShareItemLoader.loadText(from: provider) { continuation.resume(returning: $0) }
        }
        #expect(text == "LANEIGE Lip Sleeping Mask - Berry")
    }
}
#endif
