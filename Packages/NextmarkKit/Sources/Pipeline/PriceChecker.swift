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
import Model
import Library
import Extraction

/// Check Price (Docs/save_types.md): reads a product's page again and records its
/// price, and whether it can be bought. Only the page is requested; nothing about the
/// person is sent.
public struct PriceChecker: Sendable {
    public typealias Outcome = PriceCheckOutcome
    /// Loads a page in a browser engine and reads what it shows once its scripts have
    /// run (`WebPagePriceReader` in the app).
    public typealias Renderer = @Sendable (URL) async -> RenderedPage?

    private let fetcher: any PageFetcher
    private let repository: ItemRepository
    private let renderer: Renderer?

    public init(database: LibraryDatabase, fetcher: any PageFetcher = URLSessionPageFetcher(), renderer: Renderer? = nil) {
        self.fetcher = fetcher
        self.renderer = renderer
        repository = ItemRepository(database: database)
    }

    public func check(_ itemID: String, now: Date = Date()) async -> PriceCheckResult {
        guard let item = try? await repository.item(id: itemID),
              let url = item.canonicalURL.flatMap({ URL(string: $0) }), url.scheme == "https" || url.scheme == "http"
        else {
            try? await repository.markPriceChecked(forItem: itemID, now: now)
            return PriceCheckResult(outcome: .unavailable)
        }
        let reading = await read(url, forItem: itemID, currency: item.typedFields?.product?.currency, now: now)
        // Whether it can be bought, as the page says: sold out, or back (the saved variant's).
        let restocked = (try? await repository.recordAvailability(reading.availability, forItem: itemID, now: now)) ?? false
        guard let read = reading.price else {
            try? await repository.markPriceChecked(forItem: itemID, now: now)
            return PriceCheckResult(outcome: .unavailable, isBackInStock: restocked)
        }
        let price = read.price
        // In the shop's currency: "￥" on a Japanese shop's page is yen (`ShopLink.currency`),
        // as it's recorded and as the news of a change says it.
        let shopCurrency = ShopLink.currency(read.currency, at: url)
        // Another currency than before (the shop showed another region's page) starts over.
        let previousCurrency = ShopLink.currency(item.typedFields?.product?.currency, at: url)
        let outcome: Outcome
        if let before = try? await repository.recordPrice(price, currency: shopCurrency, origin: read.origin, forItem: itemID, now: now) {
            if let previousCurrency, let currency = shopCurrency, previousCurrency != currency {
                outcome = .found(price)
            } else if price < before - 0.005 {
                outcome = .dropped(from: before, to: price, currency: shopCurrency)
            } else if price > before + 0.005 {
                outcome = .rose(from: before, to: price, currency: shopCurrency)
            } else {
                outcome = .unchanged(price)
            }
        } else {
            outcome = .found(price)
        }
        return PriceCheckResult(outcome: outcome, isBackInStock: restocked)
    }

    /// What a check reads on a product's page: its price, and whether it can be bought.
    struct Reading {
        var price: ShownPrice?
        var availability: String?
    }

    /// The page's price and stock: from the page as fetched when it states a price (its
    /// tags or schema.org data), else as a browser shows it (Amazon, Target, Shein…).
    func read(_ url: URL, forItem itemID: String? = nil, currency: String? = nil, now: Date = Date()) async -> Reading {
        // A Shopify shop's variant: its price in the product's own data, which the page
        // shows only once its scripts run (`ShopifyProduct`), in the currency it had.
        if ShopifyProduct.dataURL(for: url) != nil,
           let variant = await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil, placeNamer: nil).shopifyVariant(at: url),
           let price = variant.price {
            return Reading(
                price: ShownPrice(price: price, currency: currency, origin: .page),
                availability: variant.isAvailable.map { $0 ? "InStock" : "OutOfStock" }
            )
        }
        // A sold-out product's page may state its stock but hide its price.
        var stated: String?
        if let resource = try? await fetcher.fetch(url), (200..<300).contains(resource.statusCode), let html = resource.text,
           let product = ItemExtractor.extraction(fromHTML: html, baseURL: resource.finalURL).typedFields?.product {
            stated = product.availability
            if let price = product.price {
                if let itemID { try? await repository.recordDeal(product.deal, forItem: itemID, now: now) }
                return Reading(
                    price: ShownPrice(price: price, currency: ShopLink.currency(product.currency, at: resource.finalURL), origin: product.origin ?? .page),
                    availability: product.availability
                )
            }
        }
        let page = await renderer?(url)
        if let itemID, let page {
            // What was kept of a page standing in for this one (the shop's home page)
            // gives way to this one's words, understood again.
            if let text = page.text {
                _ = try? await repository.replaceStandInPage(text, name: page.name, forItem: itemID, now: now)
            }
            // A page that shows itself only once signed in (in the shop page sheet) may
            // now name and describe the product too.
            if let description = page.description {
                try? await repository.fillPageDescription(description, forItem: itemID, now: now)
            }
            if let name = page.name { try? await repository.fillProductName(name, forItem: itemID, now: now) }
            if let image = page.imageURL { try? await repository.fillImage(image, forItem: itemID, now: now) }
            if let store = page.store { try? await repository.fillStore(store, forItem: itemID, now: now) }
            if let variant = page.variant { try? await repository.fillVariant(variant, forItem: itemID, now: now) }
            // The shop shows it only to people signed in: the item asks for the sign-in, as
            // when it was first read.
            if page.price == nil, page.signInRequired {
                try? await repository.markNeedsSignIn(forItem: itemID, now: now)
            }
            // The deal as the page shows it now: none when it showed its price without one.
            if page.price != nil {
                try? await repository.recordDeal(page.deal, forItem: itemID, now: now)
                try? await repository.recordFullPrice(page.fullPrice, forItem: itemID, now: now)
            }
        }
        // In the currency of the shop the page ended up at (a short link's).
        let price = page?.price.map { shown in
            var shown = shown
            shown.currency = ShopLink.currency(shown.currency, at: page?.finalURL)
            return shown
        }
        return Reading(price: price, availability: page?.availability ?? stated)
    }

    /// Several products, a few at a time.
    public func check(_ itemIDs: [String], now: Date = Date()) async -> [String: PriceCheckResult] {
        var outcomes: [String: PriceCheckResult] = [:]
        for chunk in stride(from: 0, to: itemIDs.count, by: 4).map({ Array(itemIDs[$0..<min($0 + 4, itemIDs.count)]) }) {
            await withTaskGroup(of: (String, PriceCheckResult).self) { group in
                for id in chunk {
                    group.addTask { (id, await check(id, now: now)) }
                }
                for await (id, outcome) in group {
                    outcomes[id] = outcome
                }
            }
        }
        return outcomes
    }
}
