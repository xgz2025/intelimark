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

/// What the Watching widget shows, and in what order (§5.12).
struct WatchingSnapshotTests {
    let now = Date(timeIntervalSince1970: 1_791_000_000)
    typealias Product = WatchingSnapshot.Product

    /// At or under the target, or back in stock, first; then those cheaper than when saved;
    /// then the rest, each as the app listed them.
    @Test func newsComesFirst() {
        let snapshot = WatchingSnapshot(generatedAt: now, isPro: true, products: [
            Product(id: "plain"),
            Product(id: "drop", isDrop: true),
            Product(id: "target", isDrop: true, isUnderTarget: true),
            Product(id: "plain2"),
            Product(id: "restocked", restockedAt: now.addingTimeInterval(-86_400)),
        ])
        #expect(snapshot.ordered(at: now).map(\.id) == ["target", "restocked", "drop", "plain", "plain2"])
        #expect(snapshot.dropCount == 2)
    }

    /// "Back in Stock" for a week, and not while it's sold out again.
    @Test func backInStockLastsAWeek() {
        let restocked = Product(id: "1", restockedAt: now)
        #expect(restocked.isBackInStock(at: now.addingTimeInterval(6 * 86_400)))
        #expect(!restocked.isBackInStock(at: now.addingTimeInterval(8 * 86_400)))
        #expect(!Product(id: "2", isSoldOut: true, restockedAt: now).isBackInStock(at: now))
        #expect(!Product(id: "3").isBackInStock(at: now))
    }

    @Test func aSnapshotIsReadAsWritten() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "watching-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try WatchingSnapshot.placeholder.save(to: url)
        #expect(WatchingSnapshot.load(from: url) == .placeholder)
    }

    @Test func widgetLinksLeadBack() {
        #expect(WidgetLink(url: WidgetLink.item("01JABC").url) == .item("01JABC"))
        #expect(WidgetLink(url: WidgetLink.pro.url) == .pro)
        #expect(WidgetLink(url: URL(string: "nextmark://item/")!) == nil)
        #expect(WidgetLink(url: URL(string: "https://example.com/item/1")!) == nil)
        #expect(WidgetLink(url: URL(string: "nextmark://elsewhere")!) == nil)
    }
}

private extension WatchingSnapshot.Product {
    init(id: String, isDrop: Bool = false, isUnderTarget: Bool = false, isSoldOut: Bool = false, restockedAt: Date? = nil) {
        self.init(id: id, name: id, isDrop: isDrop, isUnderTarget: isUnderTarget, isSoldOut: isSoldOut, restockedAt: restockedAt)
    }
}
