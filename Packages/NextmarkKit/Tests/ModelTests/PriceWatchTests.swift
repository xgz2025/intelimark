//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Testing
@testable import Model

struct PriceWatchTests {
    /// A product's own setting wins; else its groups' most frequent; else Daily with a
    /// target price; else Off.
    @Test func theSettingThatApplies() {
        #expect(PriceWatch.effective(own: .weekly, groups: [.daily], hasTargetPrice: true) == .weekly)
        #expect(PriceWatch.effective(own: .off, groups: [.daily], hasTargetPrice: true) == .off)
        #expect(PriceWatch.effective(own: nil, groups: [.off, .weekly], hasTargetPrice: false) == .weekly)
        #expect(PriceWatch.effective(own: nil, groups: [.weekly, .daily], hasTargetPrice: false) == .daily)
        #expect(PriceWatch.effective(own: nil, groups: [.off], hasTargetPrice: true) == .off)
        #expect(PriceWatch.effective(own: nil, groups: [], hasTargetPrice: true) == .daily)
        #expect(PriceWatch.effective(own: nil, groups: [], hasTargetPrice: false) == .off)
    }
}
