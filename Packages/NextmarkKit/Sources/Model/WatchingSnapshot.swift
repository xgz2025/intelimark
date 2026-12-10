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

/// The watched products as the Watching widget shows them (Docs/release_1.1.0.md §5.12):
/// written by the app after each price check, read by the widget, which never opens the
/// database. Prices are written as the app shows them, in the person's own format.
public struct WatchingSnapshot: Codable, Sendable, Equatable {
    /// The widget's kind, for the app to ask WidgetKit to show it again.
    public static let widgetKind = "Watching"

    public struct Product: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        /// The variant saved ("Berry", "Black · M"), where the name doesn't say it.
        public var variant: String?
        /// Its price now ("$24.00").
        public var price: String?
        /// The change since it was saved ("↓ $5.00").
        public var change: String?
        public var isDrop: Bool
        /// The price the person wants it at.
        public var target: String?
        public var isUnderTarget: Bool
        public var isSoldOut: Bool
        /// When a check found it in stock again after it was sold out.
        public var restockedAt: Date?
        /// Its picture: the file's name among the widget's pictures, once made small.
        public var picture: String?
        /// Where the picture came from, so it's made again only when it changes.
        public var pictureSource: String?

        public init(
            id: String, name: String, variant: String? = nil, price: String? = nil, change: String? = nil, isDrop: Bool = false,
            target: String? = nil, isUnderTarget: Bool = false, isSoldOut: Bool = false, restockedAt: Date? = nil,
            picture: String? = nil, pictureSource: String? = nil
        ) {
            self.id = id
            self.name = name
            self.variant = variant
            self.price = price
            self.change = change
            self.isDrop = isDrop
            self.target = target
            self.isUnderTarget = isUnderTarget
            self.isSoldOut = isSoldOut
            self.restockedAt = restockedAt
            self.picture = picture
            self.pictureSource = pictureSource
        }

        /// Back in stock lately: for a week after a check found it so.
        public func isBackInStock(at date: Date) -> Bool {
            guard !isSoldOut, let restockedAt else { return false }
            return date.timeIntervalSince(restockedAt) < 7 * 86_400
        }

        /// Worth seeing first: at or under its target, or back in stock.
        public func isNews(at date: Date) -> Bool {
            isUnderTarget || isBackInStock(at: date)
        }
    }

    public var generatedAt: Date
    /// The price watch is Pro: without it, the widget offers to unlock it.
    public var isPro: Bool
    public var products: [Product]

    public init(generatedAt: Date, isPro: Bool, products: [Product]) {
        self.generatedAt = generatedAt
        self.isPro = isPro
        self.products = products
    }

    /// The products in the order the widget lists them: those at or under their target or
    /// back in stock first, then those cheaper than when saved, then the rest, each as
    /// the app listed them.
    public func ordered(at date: Date) -> [Product] {
        func rank(_ product: Product) -> Int {
            product.isNews(at: date) ? 0 : product.isDrop ? 1 : 2
        }
        return products.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
            .map(\.element)
    }

    /// How many are cheaper than when saved, for the Lock Screen's line.
    public var dropCount: Int { products.filter(\.isDrop).count }

    public static let placeholder = WatchingSnapshot(
        generatedAt: Date(timeIntervalSince1970: 0),
        isPro: true,
        products: [
            Product(id: "1", name: "Linen Overshirt", variant: "Sage · M", price: "$68.00", change: "↓ $17.00", isDrop: true,
                    target: "$70.00", isUnderTarget: true),
            Product(id: "2", name: "Ceramic Pour-Over Set", price: "$42.00", change: "↓ $6.00", isDrop: true),
            Product(id: "3", name: "Trail Running Shoes", variant: "Size 42", price: "$129.00"),
        ]
    )

    public static func load(from url: URL = AppGroup.watchingSnapshotURL) -> WatchingSnapshot? {
        try? JSONDecoder().decode(WatchingSnapshot.self, from: Data(contentsOf: url))
    }

    public func save(to url: URL = AppGroup.watchingSnapshotURL) throws {
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}

/// Where a tap on a widget leads: `nextmark://item/<id>`, or `nextmark://pro` to unlock
/// what it shows.
public enum WidgetLink: Equatable, Sendable {
    case item(String)
    case pro

    public static let scheme = "nextmark"

    public var url: URL {
        switch self {
        case .item(let id): URL(string: "\(Self.scheme)://item/\(id)") ?? URL(filePath: "/")
        case .pro: URL(string: "\(Self.scheme)://pro") ?? URL(filePath: "/")
        }
    }

    public init?(url: URL) {
        guard url.scheme == Self.scheme else { return nil }
        switch url.host() {
        case "item":
            let id = url.lastPathComponent
            guard !id.isEmpty, id != "/" else { return nil }
            self = .item(id)
        case "pro":
            self = .pro
        default:
            return nil
        }
    }
}
