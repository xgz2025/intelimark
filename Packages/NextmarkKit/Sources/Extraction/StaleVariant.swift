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

extension ItemExtractor {
    /// Saved from Safari after another variant was picked: many shops change the page's
    /// address (`?skuId=`, `?preselect=`, `?var=`) but not its data, which still describes
    /// the variant it was opened at. Where the data doesn't name the variant the address
    /// does, the address is read afresh; failing that, the price the page showed (read
    /// from what was on screen) is the one kept, over its data's.
    func withChosenVariant(_ extraction: Extraction, input: ExtractionInput) async -> Extraction {
        guard let page = input.pageContext, let url = input.url, ShopifyProduct.dataURL(for: url) == nil,
              extraction.structured?.kind == .product, extraction.typedFields?.product != nil,
              SchemaOrg.missesVariant(of: url, inJSONLD: page.jsonLD)
        else { return extraction }
        if let fresh = await freshVariant(at: url) { return Self.taking(fresh, over: extraction) }
        let tags = Dictionary((page.meta ?? [:]).map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { first, _ in first })
        guard let shown = tags["laterwise:price"].flatMap({ ProductPage.shownPrice($0, currency: tags["laterwise:currency"]) })
        else { return extraction }
        var result = extraction
        result.structured?.fields.product?.price = shown.price
        result.structured?.fields.product?.currency = shown.currency ?? extraction.typedFields?.product?.currency
        result.structured?.fields.product?.origin = .shown
        return result
    }

    /// The variant's product as the page at `url` describes it, when its data names
    /// that variant.
    private func freshVariant(at url: URL) async -> ProductFields? {
        guard let resource = try? await fetcher.fetch(url), (200..<300).contains(resource.statusCode),
              (resource.mimeType ?? "text/html").contains("html"), let html = resource.text,
              !SchemaOrg.missesVariant(of: url, inJSONLD: HTMLParser.metadata(from: html, baseURL: resource.finalURL).jsonLD)
        else { return nil }
        let read = Self.extraction(fromHTML: html, baseURL: resource.finalURL)
        guard read.structured?.kind == .product, let product = read.typedFields?.product, product.price != nil else { return nil }
        return product
    }

    /// The fresh read's price, picture and variant over Safari's; the rest (the words the
    /// person saw) stays.
    static func taking(_ fresh: ProductFields, over extraction: Extraction) -> Extraction {
        guard var product = extraction.typedFields?.product else { return extraction }
        product.price = fresh.price
        product.currency = fresh.currency ?? product.currency
        product.availability = fresh.availability ?? product.availability
        product.origin = fresh.origin ?? .page
        product.variant = fresh.variant ?? product.variant
        product.name = fresh.name ?? product.name
        var result = extraction
        if let image = fresh.imageURL {
            product.imageURL = image
            result.heroImageURL = URL(string: image) ?? result.heroImageURL
        }
        result.structured?.fields.product = product
        return result
    }
}
