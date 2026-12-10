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

/// The variant chosen on an Amazon product's page: the value its page shows beside each
/// choice ("Style: Acai Mango", "Size: 0.7 Ounce (Pack of 1)"). Amazon writes it in its
/// "twister", as `<span id="inline-twister-expanded-dimension-text-style_name">Acai Mango</span>`
/// or, on older pages, `<div id="variation_style_name">… <span class="selection">Acai Mango</span>`.
public enum AmazonVariant {
    /// The values chosen, in the page's order: "Acai Mango · 0.7 Ounce".
    public static func selected(inHTML html: String) -> String? {
        var values: [(dimension: String, value: String)] = []
        func add(_ dimension: String, _ value: String) {
            guard !values.contains(where: { $0.dimension == dimension }) else { return }
            values.append((dimension, value))
        }
        for (dimension, value) in shown(after: "id=\"inline-twister-expanded-dimension-text-", in: html, selection: nil) {
            add(dimension, value)
        }
        for (dimension, value) in shown(after: "id=\"variation_", in: html, selection: "class=\"selection\"") {
            add(dimension, value)
        }
        return ProductVariant.joined(values.map { Optional(HTMLText.decodeEntities($0.value)) })
    }

    static let maxMarkers = 12
    /// How far after a choice's element its value may be.
    static let reach = 2_000

    /// Each choice's name ("style_name") and the value shown in its element, or in the
    /// element `selection` marks within it.
    private static func shown(after marker: String, in html: String, selection: String?) -> [(String, String)] {
        var found: [(String, String)] = []
        var from = html.startIndex
        while found.count < maxMarkers, let start = html.range(of: marker, range: from..<html.endIndex) {
            from = start.upperBound
            guard let quote = html[start.upperBound...].firstIndex(of: "\"") else { break }
            let dimension = String(html[start.upperBound..<quote])
            guard !dimension.isEmpty, dimension.count <= 40, dimension.allSatisfy({ $0.isLetter || $0 == "_" }) else { continue }
            let end = html.index(quote, offsetBy: reach, limitedBy: html.endIndex) ?? html.endIndex
            var window = html[quote..<end]
            // Not past the next choice's element.
            if let next = window.range(of: marker) { window = window[..<next.lowerBound] }
            if let selection {
                guard let marked = window.range(of: selection) else { continue }
                window = window[marked.upperBound...]
            }
            guard let open = window.firstIndex(of: ">") else { continue }
            let rest = window[window.index(after: open)...]
            let text = rest.prefix { $0 != "<" }.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if !text.isEmpty { found.append((dimension, text)) }
        }
        return found
    }
}
