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
@testable import Intelligence

/// A comparison group's Brief says how the shops compare, not the pages' long titles.
struct ComparisonBriefTests {
    func product(_ id: String, _ title: String, shop: String, price: Double, currency: String = "USD") -> ItemDigest {
        ItemDigest(id: id, title: title, kind: .product, offer: ItemDigest.Offer(shop: shop, price: price, currency: currency))
    }

    var mask: [ItemDigest] {
        [
            product("1", "Lip Sleeping Mask - LANEIGE", shop: "Sephora", price: 18),
            product("2", "LANEIGE Lip Sleeping Mask Gummy Bear 0.7 oz - Walmart.com", shop: "Walmart", price: 22.2),
            product("3", "LANEIGE Lip Sleeping Mask, Gummy Bear", shop: "Amazon", price: 18),
        ]
    }

    @Test func theOverviewNamesTheCheapestShops() async throws {
        let brief = try await HeuristicBriefWriter().brief(for: BriefInput(title: "LANEIGE Lip Sleeping Mask", items: mask))
        let price = 18.0.formatted(.currency(code: "USD"))
        #expect(brief.overview == "3 shops; Sephora and Amazon are cheapest at \(price).")
        #expect(!brief.overview.contains("Walmart.com"))
    }

    @Test func eachShopIsAKeyPointWithItsGap() async throws {
        let brief = try await HeuristicBriefWriter().brief(for: BriefInput(title: "LANEIGE Lip Sleeping Mask", items: mask))
        let usd: (Double) -> String = { $0.formatted(.currency(code: "USD")) }
        #expect(brief.keyPoints == ["Sephora: \(usd(18))", "Amazon: \(usd(18))", "Walmart: \(usd(22.2)) (+\(usd(4.2)))"])
    }

    @Test func oneCheapestShopIsSaidSo() {
        let offers = ComparisonBrief.offers(in: [
            product("1", "Coat", shop: "Uniqlo", price: 79), product("2", "Coat", shop: "Zalando", price: 95),
        ])
        let price = 79.0.formatted(.currency(code: "USD"))
        #expect(offers.map(ComparisonBrief.overview) == "2 shops; Uniqlo is cheapest at \(price).")
    }

    @Test func oneShopOrNoPricesIsNoComparison() {
        #expect(ComparisonBrief.offers(in: [product("1", "Coat", shop: "Amazon", price: 79), product("2", "Coat", shop: "Amazon", price: 95)]) == nil)
        #expect(ComparisonBrief.offers(in: [ItemDigest(id: "1", title: "Kyoto"), ItemDigest(id: "2", title: "Osaka")]) == nil)
    }

    @Test func pricesInAnotherCurrencyAreLeftOut() {
        let offers = ComparisonBrief.offers(in: [
            product("1", "Mask", shop: "Sephora", price: 18), product("2", "Mask", shop: "Amazon", price: 19),
            product("3", "Mask", shop: "Rakuten", price: 2_500, currency: "JPY"),
        ])
        #expect(offers?.map(\.shop) == ["Sephora", "Amazon"])
    }
}
