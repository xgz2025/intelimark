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

/// Sephora's app shares one link for every shade, naming the shade in its text: each
/// shade shared is a product of its own, and the same shade again is the one saved.
struct SharedVariantTests {
    let database: LibraryDatabase
    let store: EnvelopeStore
    let ingestor: Ingestor
    let link = URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652")

    init() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "SharedVariantTests-\(UUID().uuidString)")
        database = try LibraryDatabase.inMemory()
        store = EnvelopeStore(inboxURL: root.appending(path: "Inbox"))
        ingestor = Ingestor(store: store, database: database, itemsDirectory: root.appending(path: "Items"))
    }

    func shared(_ shade: String) -> CaptureEnvelope {
        CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: link,
            text: "Check out this product at Sephora.com - LANEIGE Lip Sleeping Mask – Intense Hydration Lip Treatment with Vitamin C - \(shade) https://www.sephora.com/product/lip-sleeping-mask-P420652"
        )
    }

    @Test func eachShadeSharedIsAProductOfItsOwn() async throws {
        let repository = ItemRepository(database: database)
        let berry = shared("Berry")
        try store.commit(berry)
        try await ingestor.ingestPending()
        try await repository.recordPrice(24, currency: "USD", forItem: berry.id.rawValue)
        try await database.writer.write { db in try db.execute(sql: "DELETE FROM job") }

        let strawberry = shared("Strawberry Shortcake")
        try store.commit(strawberry)
        #expect(try await ingestor.ingestPending() == [strawberry.id.rawValue])

        // The same shade again is the one saved, refreshed, whichever was saved first.
        try store.commit(shared("Strawberry Shortcake"))
        #expect(try await ingestor.ingestPending() == [strawberry.id.rawValue])
        try store.commit(shared("Berry"))
        #expect(try await ingestor.ingestPending() == [berry.id.rawValue])
        let count = try await database.writer.read { db in try ItemRecord.fetchCount(db) }
        #expect(count == 2)
    }

    @Test func sharedNamesWithAnotherLastPartAreTwoVariants() {
        let berry = "LANEIGE Lip Sleeping Mask – Intense Hydration Lip Treatment with Vitamin C - Berry"
        let strawberry = "LANEIGE Lip Sleeping Mask – Intense Hydration Lip Treatment with Vitamin C - Strawberry Shortcake"
        #expect(ProductMatching.sharedVariantsDiffer(berry, strawberry))
        #expect(!ProductMatching.sharedVariantsDiffer(berry, berry.uppercased()))
        // Another product, or a name with no variant set off, isn't told apart this way.
        #expect(!ProductMatching.sharedVariantsDiffer(berry, "LANEIGE Water Bank Cream - Berry"))
        #expect(!ProductMatching.sharedVariantsDiffer(berry, "LANEIGE Lip Sleeping Mask"))
        // A new price isn't a new variant.
        #expect(!ProductMatching.sharedVariantsDiffer("Wool Coat - $89.99", "Wool Coat - $79.99"))
        #expect(!ProductMatching.sharedVariantsDiffer("Wool Coat - 20% off", "Wool Coat - 30% off"))
    }

    @Test func theShadesOwnLinkReplacesTheSharedOne() async throws {
        let repository = ItemRepository(database: database)
        let strawberry = shared("Strawberry Shortcake")
        try store.commit(strawberry)
        try await ingestor.ingestPending()
        let own = try #require(URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652?skuId=2620411"))
        try await repository.applyExtraction(Extraction(canonicalURL: own), toItem: strawberry.id.rawValue, version: 1)
        #expect(try await repository.item(id: strawberry.id.rawValue)?.canonicalURL == own.absoluteString)

        // The product's own page, without a shade, keeps the link saved.
        let other = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://www.example.com/products/coat?variant=7"))
        try store.commit(other)
        try await ingestor.ingestPending()
        try await repository.applyExtraction(
            Extraction(canonicalURL: URL(string: "https://www.example.com/products/coat")), toItem: other.id.rawValue, version: 1
        )
        #expect(try await repository.item(id: other.id.rawValue)?.canonicalURL == "https://www.example.com/products/coat?variant=7")
    }
}
