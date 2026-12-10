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
@testable import Model

/// The words a comparison shows: the shop's name, the product's name without the shop's
/// code, and descriptions without HTML.
struct ShopNameTests {
    @Test func knownShopsAreNamedAsPeopleSayThem() {
        #expect(ShopName.readable(store: nil, siteName: nil, host: "www.sephora.com") == "Sephora")
        #expect(ShopName.readable(store: nil, siteName: "Walmart.com", host: "www.walmart.com") == "Walmart")
        #expect(ShopName.readable(store: nil, siteName: nil, host: "www.amazon.co.jp") == "Amazon")
        #expect(ShopName.readable(store: nil, siteName: nil, host: "item.jd.com") == "京东")
        // The marketplace, not the company selling on it.
        #expect(ShopName.readable(store: "Amazon.com Services LLC", siteName: nil, host: "www.amazon.com") == "Amazon")
    }

    @Test func otherShopsByTheirOwnNameOrAddress() {
        #expect(ShopName.readable(store: "Glossier", siteName: nil, host: "www.glossier.com") == "Glossier")
        #expect(ShopName.readable(store: nil, siteName: "Lulus.com", host: nil) == "Lulus")
        #expect(ShopName.readable(store: nil, siteName: nil, host: "www.lulus.com") == "Lulus")
        #expect(ShopName.readable(store: nil, siteName: nil, host: nil) == nil)
    }

    @Test func shopCodesAreTakenOffProductNames() {
        #expect(ProductName.cleaned("Lip Sleeping Mask P420652") == "Lip Sleeping Mask")
        #expect(ProductName.cleaned("Wireless Mouse SKU: 6505727") == "Wireless Mouse")
        #expect(ProductName.cleaned("Desk Lamp Item #10294") == "Desk Lamp")
        #expect(ProductName.cleaned("Garden Hose 50 ft 1234567890") == "Garden Hose 50 ft")
    }

    @Test func modelNumbersAndNamesStay() {
        #expect(ProductName.cleaned("Sony WH-1000XM5 Wireless Headphones") == "Sony WH-1000XM5 Wireless Headphones")
        #expect(ProductName.cleaned("Apple MacBook Air A2337") == "Apple MacBook Air A2337")
        #expect(ProductName.cleaned("Smart Item Tracker") == "Smart Item Tracker")
        #expect(ProductName.cleaned("Dyson V15 Detect") == "Dyson V15 Detect")
    }

    @Test func descriptionsLoseTheirHTML() {
        #expect(PageText.withoutTags("<p>Shop LANEIGE's Lip Sleeping Mask.</p>") == "Shop LANEIGE's Lip Sleeping Mask.")
        #expect(PageText.withoutTags("&lt;p&gt;Shop LANEIGE&#39;s mask&lt;/p&gt;") == "Shop LANEIGE's mask")
        #expect(PageText.withoutTags("<p>First.</p><p>Second &amp; <b>last</b>.</p>") == "First.\nSecond & last.")
        // Not a tag: its words stay.
        #expect(PageText.withoutTags("Fits sizes < 5 and > 2") == "Fits sizes < 5 and > 2")
        #expect(TypedFields.describing("<div>A rich overnight mask for soft, smooth lips.</div>") == "A rich overnight mask for soft, smooth lips.")
    }
}
