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
import Model

/// A page's availability, in schema.org's, Open Graph's or Shopify's words, read as in
/// stock or sold out (§5.11).
struct ProductStockTests {
    @Test(arguments: [
        ("https://schema.org/OutOfStock", ProductFields.Stock.soldOut),
        ("http://schema.org/SoldOut", .soldOut),
        ("Discontinued", .soldOut),
        ("out of stock", .soldOut),
        ("oos", .soldOut),
        ("InStock", .inStock),
        ("in stock", .inStock),
        ("https://schema.org/PreOrder", .inStock),
        ("BackOrder", .inStock),
        ("available for order", .inStock),
        ("LimitedAvailability", .inStock),
    ])
    func availabilityIsRead(_ availability: String, _ stock: ProductFields.Stock) {
        #expect(ProductFields.stock(of: availability) == stock)
    }

    @Test func anythingElseSaysNothing() {
        #expect(ProductFields.stock(of: nil) == nil)
        #expect(ProductFields.stock(of: "") == nil)
        #expect(ProductFields.stock(of: "Ask in store") == nil)
        #expect(ProductFields(availability: "OutOfStock").stock == .soldOut)
    }
}
