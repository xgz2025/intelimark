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

/// Where the person showed Laterwise a shop's price, by tapping it in the shop page
/// sheet: an element path ("#priceWrap > span.price") by the page's host. Laterwise
/// reads there first on that shop's pages, and goes back to its own way when the page
/// has no such element any more (shops change their pages). Kept on this device only:
/// a shop's phone and Mac pages aren't the same pages.
public struct PriceSpots {
    static let key = "shop.priceSpots"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func spot(forHost host: String?) -> String? {
        guard let host = host?.lowercased() else { return nil }
        return (defaults.dictionary(forKey: Self.key) as? [String: String])?[host]
    }

    public func remember(_ path: String, forHost host: String) {
        let path = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty, path.count <= 300 else { return }
        var spots = defaults.dictionary(forKey: Self.key) as? [String: String] ?? [:]
        spots[host.lowercased()] = path
        defaults.set(spots, forKey: Self.key)
    }
}
