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
import GRDB
import Model
@testable import Library

/// A price comparison's group: its name, the Brief that mustn't rename it, and how each
/// shop's row reads.
struct ComparisonTests {
    let fixture: LibraryFixture
    var groups: GroupRepository { fixture.groups }
    var now: Date { fixture.now }

    init() throws {
        fixture = try LibraryFixture()
    }

    // MARK: Naming

    @Test func aComparisonIsNamedByWhatItsProductsShare() {
        let names = [
            "LANEIGE Lip Sleeping Mask, Gummy Bear",
            "Lip Sleeping Mask P420652",
            "LANEIGE Lip Sleeping Mask Gummy Bear 0.7 oz - Walmart.com",
        ]
        #expect(ProductMatching.groupTitle(for: names, brand: "LANEIGE") == "LANEIGE Lip Sleeping Mask")
        #expect(ProductMatching.groupTitle(for: names) == "Lip Sleeping Mask")
    }

    @Test func longNamesAreCutAtAWord() {
        let title = ProductMatching.groupTitle(for: [
            "Amazon.com: Stanley Quencher H2.0 FlowState Stainless Steel Vacuum Insulated Tumbler 40 oz : Home & Kitchen",
        ])
        #expect(title == "Stanley Quencher H2.0 FlowState")
        #expect(!title.contains("Compare"))
        let six = ProductMatching.groupTitle(for: ["Big Soft Warm Wool Blend Long Coat"])
        #expect(six == "Big Soft Warm Wool Blend Long")
    }

    @Test func shopsAndCodesAreLeftOut() {
        #expect(ProductMatching.groupTitle(for: ["Wool Coat - Walmart.com"]) == "Wool Coat")
        #expect(ProductMatching.groupTitle(for: ["Amazon.com: Wool Coat"]) == "Wool Coat")
        #expect(ProductMatching.groupTitle(for: ["Lip Sleeping Mask P420652"]) == "Lip Sleeping Mask")
    }

    @Test func aShortNameStaysAsItIs() {
        #expect(ProductMatching.groupTitle(for: ["Aeron Chair", "Aeron Chair"]) == "Aeron Chair")
    }

    @Test func chineseAndJapaneseNamesAreCutByCharacters() {
        let japanese = "ラネージュ リップスリーピングマスク ベリー 20g 限定パッケージ"
        let title = ProductMatching.groupTitle(for: [japanese])
        #expect(title == String(japanese.prefix(19)) + "…")
        #expect(title.count == 20)
        #expect(ProductMatching.groupTitle(for: ["兰芝睡眠唇膜 20g"]) == "兰芝睡眠唇膜 20g")
    }

    @Test func similarProductsMakeAGroupNamedForThem() async throws {
        _ = try await product("LANEIGE Lip Sleeping Mask Gummy Bear 0.7 oz - Walmart.com", price: 22.2, url: "https://www.walmart.com/ip/123")
        let second = try await product("LANEIGE Lip Sleeping Mask, Gummy Bear", price: 18, url: "https://www.amazon.com/dp/B07XXPHQZK")
        let id = try #require(try await groups.groupSimilarProducts(itemID: second, autoAccept: true, now: now))
        #expect(try await groups.group(id: id)?.displayTitle == "LANEIGE Lip Sleeping Mask Gummy Bear")
    }

    // MARK: The Brief

    @Test func theBriefDoesntRenameAComparison() async throws {
        let first = try await product("LANEIGE Lip Sleeping Mask", price: 18, url: "https://www.sephora.com/product/P420652")
        let second = try await product("LANEIGE Lip Sleeping Mask Gummy Bear", price: 22.2, url: "https://www.walmart.com/ip/123")
        let id = try await groups.createComparisonGroup(title: "LANEIGE Lip Sleeping Mask", itemIDs: [first, second], now: now)
        try await saveBrief(titled: "Mask", to: id)
        #expect(try await groups.group(id: id)?.displayTitle == "LANEIGE Lip Sleeping Mask")
    }

    @Test func theBriefStillRenamesOtherAutomaticGroups() async throws {
        let a = try await fixture.insertItem("Kinkaku-ji")
        let b = try await fixture.insertItem("Fushimi Inari")
        let id = try await groups.addSuggestedGroup(title: "Temple", itemIDs: [a, b], now: now)
        try await groups.acceptSuggestion(id, now: now)
        try await saveBrief(titled: "Kyoto temples", to: id)
        #expect(try await groups.group(id: id)?.displayTitle == "Kyoto temples")
    }

    @Test func theBriefNeverTouchesTheNameThePersonTyped() async throws {
        let first = try await product("Wool Coat", price: 120, url: "https://a.example.com/products/coat")
        let second = try await product("Wool Coat Camel", price: 95, url: "https://b.example.com/products/coat")
        let id = try await groups.createComparisonGroup(title: "Wool Coat", itemIDs: [first, second], now: now)
        try await fixture.database.writer.write { db in
            try db.execute(sql: "UPDATE itemGroup SET userTitle = 'Winter coat' WHERE id = ?", arguments: [id])
        }
        try await saveBrief(titled: "Coats", to: id)
        let group = try #require(try await groups.group(id: id))
        #expect(group.userTitle == "Winter coat")
        #expect(group.displayTitle == "Winter coat")
    }

    // MARK: Rows

    @Test func theGapIsFromTheCheapestInTheSameCurrency() {
        let gap = ProductMatching.priceGap(price: 22.2, currency: "USD", cheapest: 18, cheapestCurrency: "USD")
        #expect(gap == "+" + ItemRecord.money(4.2, currency: "USD"))
        // Not on the cheapest row, nor across currencies, nor without a price.
        #expect(ProductMatching.priceGap(price: 18, currency: "USD", cheapest: 18, cheapestCurrency: "USD") == nil)
        #expect(ProductMatching.priceGap(price: 2_900, currency: "JPY", cheapest: 18, cheapestCurrency: "USD") == nil)
        #expect(ProductMatching.priceGap(price: nil, currency: "USD", cheapest: 18, cheapestCurrency: "USD") == nil)
    }

    @Test func theCheapestIsInTheCurrencyMostAreIn() {
        let members = [
            record("A", price: 18, currency: "USD"), record("B", price: 22.2, currency: "USD"), record("C", price: 9, currency: "GBP"),
        ]
        let currency = ProductMatching.mainCurrency(of: members)
        #expect(currency == "USD")
        #expect(ProductMatching.cheapest(members, currency: currency) == 18)
    }

    @Test func eachRowSaysWhatTellsItsProductApart() {
        let names = ["LANEIGE Lip Sleeping Mask, Gummy Bear", "Lip Sleeping Mask", "LANEIGE Lip Sleeping Mask Gummy Bear 0.7 oz"]
        #expect(ProductMatching.distinctiveName(names[2], among: names, brand: "LANEIGE") == "Gummy Bear 0.7 oz")
        #expect(ProductMatching.distinctiveName(names[0], among: names, brand: "LANEIGE") == "Gummy Bear")
        // Nothing of its own: its whole name.
        #expect(ProductMatching.distinctiveName(names[1], among: names, brand: "LANEIGE") == "Lip Sleeping Mask")
        #expect(ProductMatching.distinctiveName("兰芝睡眠唇膜", among: ["兰芝睡眠唇膜", "兰芝唇膜"]) == "兰芝睡眠唇膜")
    }

    @Test func aComparisonHasTwoProductsOrMore() {
        #expect(ProductMatching.isComparison([record("A", price: 1, currency: "USD"), record("B", price: 2, currency: "USD")]))
        #expect(!ProductMatching.isComparison([record("A", price: 1, currency: "USD")]))
    }

    // MARK: Helpers

    func product(_ name: String, price: Double, url: String) async throws -> String {
        try await fixture.insertItem(name) { item in
            item.canonicalURL = url
            item.typedFields = TypedFields(product: ProductFields(name: name, price: price, currency: "USD", origin: .page))
        }
    }

    func record(_ name: String, price: Double, currency: String) -> ItemRecord {
        var item = ItemRecord(envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, title: name), now: now)
        item.typedFields = TypedFields(product: ProductFields(name: name, price: price, currency: currency, origin: .page))
        return item
    }

    func saveBrief(titled title: String, to id: String) async throws {
        let inputs = try #require(try await groups.briefInputs(for: id))
        let brief = GroupBrief(title: title, overview: "Overview.", producer: "test", isProvisional: true)
        try await groups.saveBrief(brief, inputsHash: inputs.hash, version: 0, toGroup: id, now: now)
    }
}
