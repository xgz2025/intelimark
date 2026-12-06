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

/// A Shopify shop's variant, from the product's own data (`/products/<handle>.js`): its
/// price, name and picture. A product page shows the variant picked on it only with its
/// scripts. The page's own data, and what Safari reads of it, stay those of the variant
/// it was first opened at (LANEIGE's default shade) after another is picked and the
/// address changes to `?variant=…`.
public enum ShopifyProduct {
    public struct Variant: Sendable, Equatable {
        public var id: String
        public var name: String?
        public var price: Double?
        public var imageURL: String?
        public var isAvailable: Bool?
        /// Its choices' values: "Berry", "Black · M". Nil for a product with no variants.
        public var variant: String?
    }

    /// The product data's address for a link that names a variant:
    /// "https://us.laneige.com/products/lip-sleeping-mask?variant=1" → "…/products/lip-sleeping-mask.js".
    /// Nil for a link that names none, or isn't a product's.
    public static func dataURL(for url: URL?) -> URL? {
        guard let url, variantID(in: url) != nil, let host = url.host(), url.scheme == "https" || url.scheme == "http" else {
            return nil
        }
        let segments = url.path().split(separator: "/").map(String.init)
        // "/products/<handle>", reached as itself or under a collection ("/collections/lips/products/…").
        guard let marker = segments.lastIndex(of: "products"), marker + 1 < segments.count else { return nil }
        let handle = segments[marker + 1]
        guard !handle.isEmpty, !handle.contains("."), handle.count <= 255 else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = host
        parts.percentEncodedPath = "/products/" + handle + ".js"
        return parts.url
    }

    /// Shopify's own parameter: `?variant=50569510125620`.
    static func variantID(in url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first { $0.name == "variant" }?.value.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The variant `url` names, from the product data at `dataURL(for: url)`.
    public static func variant(named url: URL?, inData data: Data) -> Variant? {
        guard let url, let id = variantID(in: url),
              let product = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let variants = product["variants"] as? [[String: Any]],
              let variant = variants.first(where: { scalar($0["id"]) == id })
        else { return nil }
        let title = variant["title"] as? String
        // A product with no variants calls its one "Default Title".
        let named = title == nil || title == "Default Title" ? product["title"] as? String : variant["name"] as? String
        return Variant(
            id: id,
            name: named.map { HTMLText.collapseWhitespace(HTMLText.decodeEntities($0)) },
            // In the shop's smallest unit: cents.
            price: number(variant["price"]).map { $0 / 100 },
            imageURL: image(variant["featured_image"]).map { PageText.secureImage($0) },
            isAvailable: variant["available"] as? Bool,
            variant: title == "Default Title" ? nil : Self.choices(of: variant, title: title)
        )
    }

    /// The variant's price, name and picture over what the page said: the item is the variant chosen.
    static func applying(_ variant: Variant, to extraction: Extraction) -> Extraction {
        var result = extraction
        var product = result.structured?.kind == .product ? result.structured?.fields.product ?? ProductFields() : ProductFields()
        if let price = variant.price {
            product.price = price
            product.origin = .page
        }
        product.name = variant.name ?? product.name
        product.variant = variant.variant ?? product.variant
        product.imageURL = variant.imageURL ?? product.imageURL
        if let available = variant.isAvailable {
            product.availability = available ? "InStock" : "OutOfStock"
        }
        if result.structured?.kind == .product {
            result.structured?.fields.product = product
        } else if result.structured == nil {
            result.structured = StructuredData(kind: .product, fields: TypedFields(product: product))
        } else {
            return extraction
        }
        if let image = variant.imageURL.flatMap({ URL(string: $0) }) { result.heroImageURL = image }
        return result
    }

    /// A variant's choices: its `options` ("Berry", "0.7 oz"), else its title's parts
    /// ("Berry / 0.7 oz").
    private static func choices(of variant: [String: Any], title: String?) -> String? {
        var values = (variant["options"] as? [Any])?.compactMap { $0 as? String } ?? []
        if values.isEmpty { values = ["option1", "option2", "option3"].compactMap { variant[$0] as? String } }
        if values.isEmpty, let title { values = title.components(separatedBy: " / ") }
        return ProductVariant.joined(values.map { Optional(HTMLText.decodeEntities($0)) })
    }

    private static func image(_ value: Any?) -> String? {
        if let text = value as? String, !text.isEmpty { return text }
        if let object = value as? [String: Any] { return image(object["src"]) }
        return nil
    }

    private static func scalar(_ value: Any?) -> String? {
        if let number = value as? NSNumber { return number.stringValue }
        return value as? String
    }

    private static func number(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        return (value as? String).flatMap { Double($0) }
    }
}

extension ItemExtractor {
    /// A Shopify link that names a variant: its price, name and picture from the
    /// product's own data, over the page's (and over what Safari read of it).
    func withShopifyVariant(_ extraction: Extraction, url: URL?) async -> Extraction {
        guard let variant = await shopifyVariant(at: url) else { return extraction }
        return ShopifyProduct.applying(variant, to: extraction)
    }

    /// The variant a Shopify link names, read from its product's data; nil for a link
    /// that names none, or a shop that isn't Shopify.
    public func shopifyVariant(at url: URL?) async -> ShopifyProduct.Variant? {
        guard let data = ShopifyProduct.dataURL(for: url),
              let resource = try? await fetcher.fetch(data), (200..<300).contains(resource.statusCode),
              resource.mimeType.map({ $0.contains("json") || $0.contains("javascript") }) ?? true
        else { return nil }
        return ShopifyProduct.variant(named: url, inData: resource.data)
    }
}
