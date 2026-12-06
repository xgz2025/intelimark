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

/// A product's variant as the shop names it: its style, size, colour or shade.
public enum ProductVariant {
    /// The values of a variant's choices, joined: ["Black", "M"] → "Black · M". Nil when
    /// none says anything: Shopify calls a product's only variant "Default Title", and a
    /// choice not made yet reads "Select".
    public static func joined(_ values: [String?]) -> String? {
        var seen: [String] = []
        for value in values {
            guard let value else { continue }
            let text = value.split(whereSeparator: \.isWhitespace).joined(separator: " ")
                .trimmingCharacters(in: CharacterSet(charactersIn: " :·-–—|,"))
            guard !text.isEmpty, text.count <= 60, !isPlaceholder(text),
                  !seen.contains(where: { $0.caseInsensitiveCompare(text) == .orderedSame })
            else { continue }
            seen.append(text)
        }
        guard !seen.isEmpty else { return nil }
        let joined = seen.joined(separator: " · ")
        return joined.count <= 120 ? joined : nil
    }

    /// Words that stand where no choice was made, or where the product has none.
    static func isPlaceholder(_ text: String) -> Bool {
        let lowered = text.lowercased()
        if ["default title", "n/a", "none", "one size", "-"].contains(lowered) { return true }
        return lowered.hasPrefix("select") || lowered.hasPrefix("choose") || lowered.hasPrefix("please select")
            || lowered.hasPrefix("pick a")
    }

    /// Whether the product's name says the variant already ("… - Berry"), so it needn't
    /// be shown again beside it.
    public static func isNamed(_ variant: String, in name: String?) -> Bool {
        guard let name else { return false }
        let parts = variant.components(separatedBy: " · ")
        return parts.allSatisfy { name.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    /// Two variants both known and different: two products to keep, not one saved again.
    public static func differ(_ lhs: String?, _ rhs: String?) -> Bool {
        guard let lhs = joined([lhs]), let rhs = joined([rhs]) else { return false }
        return lhs.compare(rhs, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame
    }
}
