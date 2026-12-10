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

/// What a page says about itself in its `<head>` and JSON-LD blocks.
public struct HTMLMetadata: Sendable, Equatable {
    public var title: String?
    public var description: String?
    public var siteName: String?
    public var language: String?
    public var canonicalURL: URL?
    public var imageURL: URL?
    public var jsonLD: [String]
    /// Product tags (`product:price:amount`, `og:price:amount`, microdata `price`…).
    public var productTags: [String: String]
    /// A paper's or a story's tags, every value of each in page order: Google Scholar's
    /// (`citation_author`, one per author), Dublin Core's, Open Graph's `article:`.
    public var articleTags: [String: [String]]

    public init(
        title: String? = nil, description: String? = nil, siteName: String? = nil, language: String? = nil,
        canonicalURL: URL? = nil, imageURL: URL? = nil, jsonLD: [String] = [], productTags: [String: String] = [:],
        articleTags: [String: [String]] = [:]
    ) {
        self.productTags = productTags
        self.articleTags = articleTags
        self.title = title
        self.description = description
        self.siteName = siteName
        self.language = language
        self.canonicalURL = canonicalURL
        self.imageURL = imageURL
        self.jsonLD = jsonLD
    }
}

public enum HTMLParser {
    static let maxJSONLDBlocks = 10
    static let maxJSONLDCharacters = 100_000

    static let metaTag = HTMLText.regex(#"<meta\b[^>]*>"#)
    static let linkTag = HTMLText.regex(#"<link\b[^>]*>"#)
    static let htmlTag = HTMLText.regex(#"<html\b[^>]*>"#)
    static let titleElement = HTMLText.regex(#"<title\b[^>]*>(.*?)</title>"#)
    static let scriptElement = HTMLText.regex(#"<script\b([^>]*)>(.*?)</script>"#)
    static let pricedElement = HTMLText.regex(#"<[a-z]+\b[^>]*\bitemprop\s*=\s*["']price(?:Currency)?["'][^>]*>"#)
    static let productTagKeys: Set<String> = [
        "product:price:amount", "product:price:currency", "og:price:amount", "og:price:currency",
        "product:brand", "product:availability", "price", "pricecurrency",
    ]

    /// Relative URLs (images, canonical) are resolved against `baseURL`.
    public static func metadata(from html: String, baseURL: URL?) -> HTMLMetadata {
        var meta: [String: String] = [:]
        var articleTags: [String: [String]] = [:]
        for groups in HTMLText.matches(metaTag, in: html) {
            guard let tag = groups[0] else { continue }
            let attributes = HTMLText.attributes(of: tag)
            guard let key = (attributes["property"] ?? attributes["name"] ?? attributes["itemprop"])?.lowercased(),
                  let content = attributes["content"].map(HTMLText.collapseWhitespace),
                  !content.isEmpty
            else { continue }
            if ArticleTags.isArticleKey(key), articleTags[key]?.contains(content) != true, articleTags[key, default: []].count < 60 {
                articleTags[key, default: []].append(content)
            }
            if meta[key] == nil { meta[key] = content }
        }

        var canonical: URL?
        for groups in HTMLText.matches(linkTag, in: html) {
            guard let tag = groups[0] else { continue }
            let attributes = HTMLText.attributes(of: tag)
            let rel = attributes["rel"]?.lowercased().split(separator: " ") ?? []
            if rel.contains("canonical"), let href = attributes["href"] {
                canonical = resolve(href, against: baseURL)
                break
            }
        }

        let documentTitle = HTMLText.matches(titleElement, in: html).first?[1]
            .map { HTMLText.collapseWhitespace(HTMLText.decodeEntities($0)) }
        let language = HTMLText.matches(htmlTag, in: html).first?[0]
            .flatMap { HTMLText.attributes(of: $0)["lang"] }

        var productTags = meta.filter { productTagKeys.contains($0.key) }
        // Microdata on any element: <span itemprop="price" content="12.99">.
        for groups in HTMLText.matches(pricedElement, in: html) {
            guard let tag = groups[0] else { continue }
            let attributes = HTMLText.attributes(of: tag)
            guard let property = attributes["itemprop"]?.lowercased(), let content = attributes["content"], !content.isEmpty else { continue }
            productTags[property] = productTags[property] ?? content
        }

        return HTMLMetadata(
            title: nonEmpty(meta["og:title"] ?? documentTitle ?? meta["twitter:title"]),
            description: nonEmpty(meta["og:description"] ?? meta["description"] ?? meta["twitter:description"]),
            siteName: nonEmpty(meta["og:site_name"] ?? meta["application-name"]),
            language: nonEmpty(language),
            canonicalURL: canonical ?? meta["og:url"].flatMap { resolve($0, against: baseURL) },
            // Shopify's themes write `og:image` as plain http, its https copy as `secure_url`.
            imageURL: PageText.secureImage(
                (meta["og:image:secure_url"] ?? meta["og:image"] ?? meta["og:image:url"] ?? meta["twitter:image"])
                    .flatMap { resolve($0, against: baseURL) }
            ),
            jsonLD: jsonLDBlocks(in: html),
            productTags: productTags,
            articleTags: articleTags
        )
    }

    static func jsonLDBlocks(in html: String) -> [String] {
        var blocks: [String] = []
        for groups in HTMLText.matches(scriptElement, in: html) {
            guard blocks.count < maxJSONLDBlocks,
                  let attributeText = groups[1], let body = groups[2],
                  HTMLText.attributes(of: "<script \(attributeText)>")["type"]?.lowercased() == "application/ld+json"
            else { continue }
            var json = body.trimmingCharacters(in: .whitespacesAndNewlines)
            for wrapper in ["<!--", "-->", "//<![CDATA[", "//]]>", "<![CDATA[", "]]>"] {
                json = json.replacingOccurrences(of: wrapper, with: "")
            }
            json = json.trimmingCharacters(in: .whitespacesAndNewlines)
            if !json.isEmpty { blocks.append(String(json.prefix(maxJSONLDCharacters))) }
        }
        return blocks
    }

    static func resolve(_ reference: String, against baseURL: URL?) -> URL? {
        let trimmed = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed, relativeTo: baseURL)?.absoluteURL,
              url.scheme == "http" || url.scheme == "https"
        else { return nil }
        return url
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}
