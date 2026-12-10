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
import Capture
import Library
import Extraction
@testable import Pipeline

/// A watched product that's sold out is labelled so, and a check that finds it in stock
/// again says so once (Docs/release_1.1.0.md §5.11).
struct BackInStockTests {
    let now = Date(timeIntervalSince1970: 1_791_000_000)

    /// The shop's page, as it is at each check.
    final class Shop: @unchecked Sendable {
        private let lock = NSLock()
        private var _availability = "OutOfStock"
        var availability: String {
            get { lock.withLock { _availability } }
            set { lock.withLock { _availability = newValue } }
        }

        var fetcher: StubFetcher {
            StubFetcher { [self] url in
                let html = """
                    <html><head><title>Lip Sleeping Mask</title>
                    <script type="application/ld+json">
                    {"@context": "https://schema.org", "@type": "Product", "name": "Lip Sleeping Mask",
                     "offers": {"@type": "Offer", "price": "24.00", "priceCurrency": "USD",
                                "availability": "https://schema.org/\(availability)"}}
                    </script></head><body><h1>Lip Sleeping Mask</h1></body></html>
                    """
                return FetchedResource(data: Data(html.utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url)
            }
        }
    }

    func savedProduct(in harness: PipelineHarness) async throws -> String {
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://shop.example.com/p/lip-sleeping-mask"),
            title: "Lip Sleeping Mask"
        )
        try await harness.capture(envelope, now: now)
        try await harness.repository.recordPrice(24, currency: "USD", forItem: envelope.id.rawValue, now: now)
        return envelope.id.rawValue
    }

    @Test func aProductBackInStockIsSaidOnce() async throws {
        let harness = try PipelineHarness()
        let id = try await savedProduct(in: harness)
        let shop = Shop()
        let checker = PriceChecker(database: harness.database, fetcher: shop.fetcher)

        let soldOut = await checker.check(id, now: now.addingTimeInterval(86_400))
        #expect(soldOut.outcome == .unchanged(24))
        #expect(!soldOut.isBackInStock)
        let item = try #require(try await harness.repository.item(id: id))
        #expect(item.typedFields?.product?.stock == .soldOut)
        #expect(item.card.isSoldOut)

        shop.availability = "InStock"
        let back = now.addingTimeInterval(2 * 86_400)
        let restocked = await checker.check(id, now: back)
        #expect(restocked.isBackInStock)
        let product = try #require(try await harness.repository.item(id: id)?.typedFields?.product)
        #expect(product.stock == .inStock)
        #expect(product.restockedAt == back)
        #expect(try await harness.repository.item(id: id)?.card.isSoldOut == false)

        // Still in stock: nothing more to say.
        let again = await checker.check(id, now: now.addingTimeInterval(3 * 86_400))
        #expect(!again.isBackInStock)
    }

    /// In stock from the start (or never said): no news when a check finds it in stock.
    @Test func inStockFromTheStartIsNoNews() async throws {
        let harness = try PipelineHarness()
        let id = try await savedProduct(in: harness)
        let shop = Shop()
        shop.availability = "InStock"
        let checker = PriceChecker(database: harness.database, fetcher: shop.fetcher)
        #expect(await checker.check(id, now: now.addingTimeInterval(86_400)).isBackInStock == false)
    }

    /// A page that says nothing of its stock keeps what was known.
    @Test func aPageSayingNothingKeepsTheStockKnown() async throws {
        let harness = try PipelineHarness()
        let id = try await savedProduct(in: harness)
        #expect(try await harness.repository.recordAvailability("OutOfStock", forItem: id, now: now) == false)
        #expect(try await harness.repository.recordAvailability(nil, forItem: id, now: now) == false)
        #expect(try await harness.repository.recordAvailability("Ask in store", forItem: id, now: now) == false)
        #expect(try await harness.repository.item(id: id)?.typedFields?.product?.stock == .soldOut)
    }
}
