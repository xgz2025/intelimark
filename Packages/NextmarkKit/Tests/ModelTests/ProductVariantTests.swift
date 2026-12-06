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

/// A product's variant in the shop's words, and when two differ.
struct ProductVariantTests {
    @Test func choicesAreJoinedWithoutPlaceholders() {
        #expect(ProductVariant.joined(["Black", " M "]) == "Black · M")
        #expect(ProductVariant.joined(["Berry", "berry", nil, ""]) == "Berry")
        #expect(ProductVariant.joined(["Default Title"]) == nil)
        #expect(ProductVariant.joined(["Select a size"]) == nil)
        #expect(ProductVariant.joined([String(repeating: "x", count: 61)]) == nil)
    }

    @Test func aVariantTheNameSaysIsntRepeated() {
        #expect(ProductVariant.isNamed("Berry", in: "Lip Sleeping Mask - Berry"))
        #expect(ProductVariant.isNamed("black · m", in: "Wool Coat, Black, M"))
        #expect(!ProductVariant.isNamed("Gummy Bear", in: "Lip Sleeping Mask - Berry"))
        #expect(!ProductVariant.isNamed("Berry", in: nil))
    }

    @Test func twoKnownVariantsThatDifferAreTwoProducts() {
        #expect(ProductVariant.differ("Berry", "Gummy Bear"))
        #expect(!ProductVariant.differ("Berry", "berry"))
        // Unknown on either side: not told apart this way.
        #expect(!ProductVariant.differ(nil, "Berry"))
        #expect(!ProductVariant.differ("Berry", nil))
    }
}
