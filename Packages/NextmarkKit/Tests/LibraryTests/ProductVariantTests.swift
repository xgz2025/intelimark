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
import Capture
@testable import Library

/// A product's variant: shown with it, kept when its page is read again, and another
/// variant saved from the same page is a product of its own.
struct ProductVariantLibraryTests {
    let now = Date(timeIntervalSince1970: 1_791_000_000)
    let database: LibraryDatabase
    let items: ItemRepository
    let store: EnvelopeStore
    let ingestor: Ingestor

    init() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "ProductVariantTests-\(UUID().uuidString)")
        database = try LibraryDatabase.inMemory()
        items = ItemRepository(database: database)
        store = EnvelopeStore(inboxURL: root.appending(path: "Inbox"))
        ingestor = Ingestor(store: store, database: database, itemsDirectory: root.appending(path: "Items"))
    }

    func product(_ name: String, variant: String? = nil, url: String = "https://www.amazon.com/dp/B0D1ACAIMG") async throws -> String {
        var item = ItemRecord(
            envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: url), title: name), now: now
        )
        item.typedFields = TypedFields(product: ProductFields(
            name: name, price: 24, currency: "USD", store: "Amazon", origin: .page, variant: variant
        ))
        let record = item
        try await database.writer.write { db in try record.insert(db) }
        return item.id
    }

    @Test func theVariantIsShownFirstUnlessTheNameSaysIt() async throws {
        let id = try await product("LANEIGE Lip Sleeping Mask", variant: "Acai Mango")
        #expect(try await items.item(id: id)?.card.byline == "Acai Mango · Amazon")
        let named = try await product("LANEIGE Lip Sleeping Mask - Berry", variant: "Berry")
        #expect(try await items.item(id: named)?.card.byline == "Amazon")
    }

    @Test func aPagesVariantFillsOnlyAProductWithoutOne() async throws {
        let id = try await product("LANEIGE Lip Sleeping Mask")
        try await items.fillVariant("  Acai Mango ", forItem: id, now: now)
        #expect(try await items.item(id: id)?.typedFields?.product?.variant == "Acai Mango")
        try await items.fillVariant("Berry", forItem: id, now: now)
        #expect(try await items.item(id: id)?.typedFields?.product?.variant == "Acai Mango")
    }

    @Test func theVariantIsKeptWhenThePageNoLongerSaysIt() {
        let before = TypedFields(product: ProductFields(name: "Mask", price: 24, origin: .page, variant: "Acai Mango"))
        let again = TypedFields(product: ProductFields(name: "Mask", price: 22, origin: .page))
        #expect(ItemRepository.keepingCorrections(again, from: before)?.product?.variant == "Acai Mango")
        // One the page names now is the page's.
        let named = TypedFields(product: ProductFields(name: "Mask", price: 22, origin: .page, variant: "Berry"))
        #expect(ItemRepository.keepingCorrections(named, from: before)?.product?.variant == "Berry")
    }

    @Test func theVariantThePersonGaveStays() async throws {
        let id = try await product("Wool Coat", url: "https://shop.example.com/coat")
        try await items.correct(.product(name: "Wool Coat", price: 120, currency: "USD", store: "Example", variant: "Navy · L"), forItem: id, now: now)
        let corrected = try #require(try await items.item(id: id)?.typedFields)
        #expect(corrected.product?.variant == "Navy · L")
        let read = TypedFields(product: ProductFields(name: "Wool Coat", price: 110, origin: .page, variant: "Black · M"))
        #expect(ItemRepository.keepingCorrections(read, from: corrected)?.product?.variant == "Navy · L")
    }

    /// Saved from Safari twice from the same Amazon link, with another style chosen the
    /// second time: two products. The same style again is the one saved.
    @Test func anotherVariantChosenOnThePageIsAProductOfItsOwn() async throws {
        func saved(_ variant: String) -> CaptureEnvelope {
            CaptureEnvelope(
                id: ULID(), device: "d", surface: .safariExtension, url: URL(string: "https://www.amazon.com/dp/B0D1ACAIMG?th=1&psc=1"),
                title: "LANEIGE Lip Sleeping Mask",
                pageContext: PageContext(excerpt: "LANEIGE Lip Sleeping Mask", meta: ["laterwise:variant": variant])
            )
        }
        let acai = saved("Acai Mango")
        try store.commit(acai)
        try await ingestor.ingestPending()
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: acai.id.rawValue) else { return }
            item.typedFields = TypedFields(product: ProductFields(name: "LANEIGE Lip Sleeping Mask", price: 24, origin: .page, variant: "Acai Mango"))
            item.extractVersion = 1
            try item.update(db)
            try db.execute(sql: "DELETE FROM job")
        }
        let berry = saved("Berry")
        try store.commit(berry)
        #expect(try await ingestor.ingestPending() == [berry.id.rawValue])
        try store.commit(saved("Acai Mango"))
        #expect(try await ingestor.ingestPending() == [acai.id.rawValue])
    }
}
