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

/// What a comparison group's Brief says: the same product from several shops, which is
/// cheapest and by how much ("3 shops; Sephora and Amazon are cheapest at $18.00"),
/// rather than its pages' long titles one after another. Worked out from the saved
/// prices, so the model never has to: it can't get a price wrong that it doesn't write.
enum ComparisonBrief {
    /// The offers in the currency most of them are in, cheapest first; nil unless they
    /// come from two shops or more.
    static func offers(in items: [ItemDigest]) -> [ItemDigest.Offer]? {
        let all = items.compactMap(\.offer)
        let currency = Dictionary(grouping: all, by: \.currency)
            .max { lhs, rhs in lhs.value.count != rhs.value.count ? lhs.value.count < rhs.value.count : (lhs.key ?? "") > (rhs.key ?? "") }?
            .key
        // Cheapest first; equal prices in the order the items came.
        let offers = all.filter { $0.currency == currency }.enumerated()
            .sorted { ($0.element.price, $0.offset) < ($1.element.price, $1.offset) }
            .map(\.element)
        return Set(offers.map(\.shop)).count >= 2 ? offers : nil
    }

    /// "3 shops; Sephora and Amazon are cheapest at $18.00."
    static func overview(_ offers: [ItemDigest.Offer]) -> String {
        let shops = Set(offers.map(\.shop)).count
        guard let lowest = offers.first else { return "" }
        let cheapest = names(of: offers.filter { $0.price - lowest.price < 0.005 })
        let price = money(lowest.price, currency: lowest.currency)
        if cheapest.count == 1 {
            return String(localized: "\(shops) shops; \(cheapest[0]) is cheapest at \(price).")
        }
        return String(localized: "\(shops) shops; \(cheapest.formatted(.list(type: .and))) are cheapest at \(price).")
    }

    /// One line per shop, cheapest first: "Sephora: $18.00", "Walmart: $22.20 (+$4.20)".
    static func keyPoints(_ offers: [ItemDigest.Offer]) -> [String] {
        guard let lowest = offers.first?.price else { return [] }
        var seen = Set<String>()
        return offers.compactMap { offer in
            guard seen.insert(offer.shop).inserted else { return nil }
            let price = money(offer.price, currency: offer.currency)
            let gap = offer.price - lowest
            guard gap >= 0.005 else { return "\(offer.shop): \(price)" }
            return "\(offer.shop): \(price) (+\(money(gap, currency: offer.currency)))"
        }
    }

    /// The comparison as the model is told it, in English like the rest of its prompt.
    static func promptLine(_ offers: [ItemDigest.Offer]) -> String {
        "Price comparison, cheapest first: " + keyPoints(offers).joined(separator: "; ")
    }

    /// Each shop once, in the order given.
    static func names(of offers: [ItemDigest.Offer]) -> [String] {
        var names: [String] = []
        for offer in offers where !names.contains(offer.shop) {
            names.append(offer.shop)
        }
        return names
    }

    static func money(_ amount: Double, currency: String?) -> String {
        guard let currency else { return amount.formatted(.number.precision(.fractionLength(2))) }
        return amount.formatted(.currency(code: currency))
    }
}
