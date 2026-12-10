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
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Model
@testable import Library

/// The Watching widget's snapshot: the watched products as the app shows them, and their
/// pictures made small in a directory of the widget's own (§5.12).
struct WatchingWidgetTests {
    let now = Date(timeIntervalSince1970: 1_791_000_000)
    let database: LibraryDatabase
    let items: ItemRepository
    let root = FileManager.default.temporaryDirectory.appending(path: "WatchingWidgetTests-\(UUID().uuidString)")

    init() throws {
        database = try LibraryDatabase.inMemory()
        items = ItemRepository(database: database)
    }

    func product(_ name: String, price: Double, url: String, variant: String? = nil) async throws -> String {
        var item = ItemRecord(
            envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: url), title: name), now: now
        )
        item.typedFields = TypedFields(product: ProductFields(
            name: name, price: price, currency: "USD", originalPrice: price, origin: .page, variant: variant
        ))
        let record = item
        try await database.writer.write { db in try record.insert(db) }
        return item.id
    }

    @Test func watchedProductsAreListedAsShown() async throws {
        let mask = try await product("Lip Sleeping Mask", price: 24, url: "https://shop.example.com/p/mask", variant: "Berry")
        let kettle = try await product("Gooseneck Kettle", price: 80, url: "https://shop.example.com/p/kettle")
        _ = try await product("Desk Lamp", price: 40, url: "https://shop.example.com/p/lamp")
        // A target price watches it daily; the kettle is watched by hand.
        try await items.setTargetPrice(20, forItem: mask, now: now)
        try await items.setPriceWatch(.weekly, forItem: kettle, now: now)
        try await items.recordPrice(19, currency: "USD", forItem: mask, now: now.addingTimeInterval(86_400))

        let products = try await items.watchingProducts()
        #expect(Set(products.map(\.id)) == [mask, kettle])
        let shown = try #require(products.first { $0.id == mask })
        #expect(shown.name == "Lip Sleeping Mask")
        #expect(shown.variant == "Berry")
        #expect(shown.price == ItemRecord.money(19, currency: "USD"))
        #expect(shown.change == "↓ " + ItemRecord.money(5, currency: "USD"))
        #expect(shown.isDrop)
        #expect(shown.target == ItemRecord.money(20, currency: "USD"))
        #expect(shown.isUnderTarget)
        #expect(!shown.isSoldOut)
    }

    /// A small JPEG, as a product's picture.
    func picture(at url: URL) throws {
        let context = try #require(CGContext(
            data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.8, green: 0.3, blue: 0.4, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
        let image = try #require(context.makeImage())
        let output = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        #expect(CGImageDestinationFinalize(output))
    }

    @Test func picturesAreMadeSmallOnceAndTakenAwayWhenGone() async throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appending(path: "mask.jpg")
        try picture(at: source)
        let snapshotURL = root.appending(path: "watching.json")
        let picturesURL = root.appending(path: "Pictures")
        let mask = WatchingSnapshot.Product(id: "mask", name: "Lip Sleeping Mask", price: "$19.00", pictureSource: source.absoluteString)

        #expect(await WatchingWidgetFeed.write([mask], isPro: true, itemsDirectory: nil, snapshotURL: snapshotURL, picturesURL: picturesURL, now: now))
        let written = try #require(WatchingSnapshot.load(from: snapshotURL))
        #expect(written.isPro)
        #expect(written.products.first?.picture == "mask.jpg")
        let small = try #require(CGImageSourceCreateWithURL(picturesURL.appending(path: "mask.jpg") as CFURL, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(small, 0, nil) as? [CFString: Any])
        #expect((properties[kCGImagePropertyPixelWidth] as? Int) == WatchingWidgetFeed.pictureSize)

        // Nothing changed: nothing to write, nothing to reload.
        #expect(await WatchingWidgetFeed.write([mask], isPro: true, itemsDirectory: nil, snapshotURL: snapshotURL, picturesURL: picturesURL, now: now) == false)

        // Without Pro the widget offers Pro: no products, no pictures.
        #expect(await WatchingWidgetFeed.write([mask], isPro: false, itemsDirectory: nil, snapshotURL: snapshotURL, picturesURL: picturesURL, now: now))
        #expect(WatchingSnapshot.load(from: snapshotURL)?.products.isEmpty == true)
        #expect(try FileManager.default.contentsOfDirectory(atPath: picturesURL.path(percentEncoded: false)).isEmpty)
    }
}
