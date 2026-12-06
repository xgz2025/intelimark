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

/// The variant a shop's app shared, found on the product's page: Sephora's app shares one
/// link for every shade, with the shade only in its text ("… Vitamin C - Strawberry
/// Shortcake"), while its page lists every shade with its own `skuId`, price and picture.
/// The item is then the shade's: `…-P420652?skuId=2620411`, the link a save from
/// sephora.com gets, whose price checks are the shade's.
enum ShopVariant {
    struct SKU: Equatable {
        var id: String
        var price: Double?
        var currency: String?
        var imageURL: String?
        /// Its shade and size in the shop's words: "Berry · 0.7 oz/ 20 g".
        var variant: String?
    }

    /// The shared variant's extraction: its own link, price and picture, where the page
    /// lists it; else the extraction as it was.
    static func choosing(sharedIn text: String?, html: String, page: URL, extraction: Extraction) -> Extraction {
        if let id = ShopLink.variantID(in: page) { return naming(id, html: html, page: page, extraction: extraction) }
        guard ProductPage.isShop(page),
              let name = SharedText.productName(in: text), let variant = SharedText.variantPart(of: name)?.variant,
              let sku = Self.sku(named: variant, inHTML: html),
              var link = URLComponents(url: page, resolvingAgainstBaseURL: false)
        else { return extraction }
        link.queryItems = (link.queryItems ?? []) + [URLQueryItem(name: "skuId", value: sku.id)]
        var result = extraction
        result.canonicalURL = link.url ?? extraction.canonicalURL
        if let image = sku.imageURL.map({ PageText.secureImage($0) }) {
            result.heroImageURL = URL(string: image) ?? result.heroImageURL
        }
        if var product = result.structured?.fields.product, result.structured?.kind == .product {
            if let price = sku.price {
                product.price = price
                product.currency = sku.currency ?? product.currency
                product.origin = .page
            }
            product.imageURL = sku.imageURL.map { PageText.secureImage($0) } ?? product.imageURL
            // Named with its shade, as the app named it, so two shades read apart.
            if let named = product.name, !named.localizedCaseInsensitiveContains(variant) {
                product.name = named + " - " + variant
            }
            product.variant = sku.variant ?? ProductVariant.joined([variant])
            result.structured?.fields.product = product
        }
        return result
    }

    /// A page whose link names its variant (Sephora's `?skuId=`): the variant's shade and
    /// size, from the page's own data, where its schema.org data said none.
    static func naming(_ id: String, html: String, page: URL, extraction: Extraction) -> Extraction {
        guard ProductPage.isShop(page), extraction.structured?.kind == .product,
              var product = extraction.structured?.fields.product, product.variant == nil,
              let variant = Self.sku(matching: { object in scalar(object["skuId"]) == id }, inHTML: html)?.variant
        else { return extraction }
        product.variant = variant
        var result = extraction
        result.structured?.fields.product = product
        return result
    }

    static let maxBlockCharacters = 3_000_000
    static let maxNodes = 200_000

    /// The SKU the page names `variant` (its `variationValue`), in the page's own data
    /// (`<script type="application/json">`, Sephora's `linkStore`).
    static func sku(named variant: String, inHTML html: String) -> SKU? {
        let wanted = normalized(variant)
        guard !wanted.isEmpty else { return nil }
        return sku(matching: { object in (object["variationValue"] as? String).map(normalized) == wanted }, inHTML: html)
    }

    /// The first SKU in the page's own data that `matches`.
    static func sku(matching matches: ([String: Any]) -> Bool, inHTML html: String) -> SKU? {
        for groups in HTMLText.matches(HTMLParser.scriptElement, in: html) {
            guard let attributeText = groups[1], let body = groups[2], body.count <= maxBlockCharacters,
                  let type = HTMLText.attributes(of: "<script \(attributeText)>")["type"]?.lowercased(),
                  type == "application/json" || type == "text/json",
                  let json = try? JSONSerialization.jsonObject(with: Data(body.utf8), options: [.fragmentsAllowed])
            else { continue }
            var visited = 0
            if let found = search(json, matching: matches, visited: &visited) { return found }
        }
        return nil
    }

    private static func search(_ value: Any, matching matches: ([String: Any]) -> Bool, visited: inout Int) -> SKU? {
        visited += 1
        guard visited < maxNodes else { return nil }
        if let object = value as? [String: Any] {
            if let id = scalar(object["skuId"]), object["variationValue"] != nil || object["size"] != nil, matches(object) {
                let shown = [object["salePrice"], object["listPrice"]].lazy.compactMap { $0 as? String }
                    .compactMap { PriceText.find(in: $0) }.first
                let variant = ProductVariant.joined([
                    (object["variationValue"] as? String).map { HTMLText.decodeEntities($0) },
                    (object["size"] as? String).map { HTMLText.decodeEntities($0) },
                ])
                return SKU(id: id, price: shown?.0, currency: shown?.1, imageURL: image(of: id, in: object), variant: variant)
            }
            for child in object.values {
                if let found = search(child, matching: matches, visited: &visited) { return found }
            }
        } else if let array = value as? [Any] {
            for child in array {
                if let found = search(child, matching: matches, visited: &visited) { return found }
            }
        }
        return nil
    }

    /// The SKU's own picture: an address with its ID in it, its main one where it has
    /// several ("/productimages/sku/s2620411-main-zoom.jpg", not "…-av-01-zoom.jpg").
    private static func image(of id: String, in object: [String: Any]) -> String? {
        var found: [String] = []
        collectImages(of: id, in: object, depth: 0, into: &found)
        return found.first { $0.lowercased().contains("main") } ?? found.first
    }

    private static func collectImages(of id: String, in value: Any, depth: Int, into found: inout [String]) {
        guard depth < 4, found.count < 20 else { return }
        if let text = value as? String {
            let lowered = text.lowercased()
            if (lowered.hasPrefix("http") || lowered.hasPrefix("//")) && lowered.contains("s\(id)") { found.append(text) }
        } else if let object = value as? [String: Any] {
            // In the same order every time: a dictionary's isn't.
            for key in object.keys.sorted() {
                if let child = object[key] { collectImages(of: id, in: child, depth: depth + 1, into: &found) }
            }
        } else if let array = value as? [Any] {
            for child in array { collectImages(of: id, in: child, depth: depth + 1, into: &found) }
        }
    }

    private static func scalar(_ value: Any?) -> String? {
        if let text = value as? String, !text.isEmpty { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    /// "Strawberry  Shortcake" and "strawberry shortcake" are one shade.
    static func normalized(_ text: String) -> String {
        HTMLText.collapseWhitespace(HTMLText.decodeEntities(text)).lowercased()
    }
}
