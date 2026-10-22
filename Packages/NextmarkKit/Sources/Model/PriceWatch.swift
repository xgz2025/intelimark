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

/// How often a saved product's price is checked (Pro): set on the item, or on a
/// group for its products. Laterwise reads the price itself where it can, and
/// reminds the person to look where it can't (a shop that shows it only once signed
/// in, a link only the shop's app opens).
public enum PriceWatch: String, Codable, Sendable, CaseIterable {
    case off, daily, weekly

    /// Time between checks; a little under a day or a week, so a check at about the
    /// same time each day or week isn't put off by a few minutes.
    public var interval: TimeInterval? {
        switch self {
        case .off: nil
        case .daily: 20 * 3600
        case .weekly: 6.5 * 86_400
        }
    }

    /// The more often checked of two settings.
    static func oftener(_ lhs: PriceWatch?, _ rhs: PriceWatch?) -> PriceWatch? {
        let order: [PriceWatch?] = [nil, .off, .weekly, .daily]
        let left = order.firstIndex(of: lhs) ?? 0
        let right = order.firstIndex(of: rhs) ?? 0
        return left >= right ? lhs : rhs
    }

    /// The setting that applies to a product: its own; else the most frequent of its
    /// groups' (a group set to Off doesn't hold back another set to Daily); else Daily
    /// for a product with a target price (it's being watched), else Off.
    public static func effective(own: PriceWatch?, groups: [PriceWatch?], hasTargetPrice: Bool) -> PriceWatch {
        if let own { return own }
        if let fromGroups = groups.reduce(nil, oftener) { return fromGroups }
        return hasTargetPrice ? .daily : .off
    }
}
