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

/// Which variant a shop's link names, and picture addresses the app can load.
struct ShopLinkTests {
    @Test func amazonsASINIsReadFromItsLinks() {
        #expect(ShopLink.amazonASIN(URL(string: "https://www.amazon.com/LANEIGE-Mask/dp/B07XXPHQZK/ref=sr_1_1")) == "B07XXPHQZK")
        #expect(ShopLink.amazonASIN(URL(string: "https://www.amazon.co.jp/gp/aw/d/B0D1ACAIMG?psc=1")) == "B0D1ACAIMG")
        #expect(ShopLink.amazonASIN(URL(string: "https://a.co/d/0by9psUg")) == nil)
        #expect(ShopLink.amazonASIN(URL(string: "https://www.example.com/dp/B07XXPHQZK")) == nil)
    }

    @Test func aCanonicalLinkToAnotherVariantIsKnown() {
        let berry = URL(string: "https://www.amazon.com/LANEIGE-Mask/dp/B07XXPHQZK")
        let acai = URL(string: "https://www.amazon.com/dp/B0D1ACAIMG?th=1&psc=1")
        #expect(ShopLink.namesAnotherVariant(canonical: berry, page: acai))
        #expect(!ShopLink.namesAnotherVariant(canonical: berry, page: URL(string: "https://www.amazon.com/dp/B07XXPHQZK?psc=1")))

        // Shopify's canonical link is the product's, whichever variant was chosen.
        let product = URL(string: "https://us.laneige.com/products/lip-sleeping-mask-topper")
        #expect(ShopLink.namesAnotherVariant(canonical: product, page: URL(string: "https://us.laneige.com/products/lip-sleeping-mask-topper?variant=50569510748212")))
        #expect(ShopLink.namesAnotherVariant(canonical: product, page: URL(string: "https://us.laneige.com/collections/lips/products/lip-sleeping-mask-topper?variant=1")))
        #expect(!ShopLink.namesAnotherVariant(canonical: product, page: product))
        // Another product's page, or another shop's, isn't a variant of it.
        #expect(!ShopLink.namesAnotherVariant(canonical: product, page: URL(string: "https://us.laneige.com/products/water-bank?variant=1")))
        #expect(!ShopLink.namesAnotherVariant(canonical: product, page: URL(string: "https://example.com/products/lip-sleeping-mask-topper?variant=1")))
    }

    @Test func aSharedTextNamesItsProductAndVariant() throws {
        let text = "Check out this product at Sephora.com - LANEIGE Lip Sleeping Mask – Intense Hydration Lip Treatment with Vitamin C - Strawberry Shortcake https://www.sephora.com/product/lip-sleeping-mask-P420652"
        let name = try #require(SharedText.productName(in: text))
        #expect(name == "LANEIGE Lip Sleeping Mask – Intense Hydration Lip Treatment with Vitamin C - Strawberry Shortcake")
        let parts = try #require(SharedText.variantPart(of: name))
        #expect(parts.product == "LANEIGE Lip Sleeping Mask – Intense Hydration Lip Treatment with Vitamin C")
        #expect(parts.variant == "Strawberry Shortcake")
        #expect(SharedText.variantPart(of: "Aeron Chair") == nil)
        #expect(SharedText.productName(in: "https://www.sephora.com/product/x") == nil)
    }

    @Test func aVariantsOwnLinkIsKnown() {
        let shared = URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652")
        #expect(ShopLink.addsVariant(to: shared, resolved: URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652?skuId=2620411")))
        #expect(!ShopLink.addsVariant(to: shared, resolved: shared))
        #expect(!ShopLink.addsVariant(to: URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652?skuId=1"),
                                      resolved: URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652?skuId=2")))
    }

    @Test func anAmazonVariantsPageIsOpenedWithItSelected() {
        let page = URL(string: "https://www.amazon.com/dp/B0D1ACAIMG?ref_=cm_sw_r_apan&th=1")
        #expect(ShopLink.amazonVariantSelected(page)?.absoluteString == "https://www.amazon.com/dp/B0D1ACAIMG?ref_=cm_sw_r_apan&th=1&psc=1")
        // Selected already, or not an Amazon product's page: nothing to do.
        #expect(ShopLink.amazonVariantSelected(URL(string: "https://www.amazon.com/dp/B0D1ACAIMG?psc=1")) == nil)
        #expect(ShopLink.amazonVariantSelected(URL(string: "https://a.co/d/01KOImPU")) == nil)
        #expect(ShopLink.amazonVariantSelected(URL(string: "https://www.amazon.com/s?k=lip+mask")) == nil)
    }

    /// Other shops name the variant chosen in their own parameter, with the product's
    /// page, the same for every variant, as canonical: the chosen one's link is kept.
    @Test func otherShopsVariantLinksAreKnown() {
        let cases: [(canonical: String, page: String)] = [
            ("https://www.target.com/p/stanley-quencher-40oz/-/A-87654321", "https://www.target.com/p/stanley-quencher-40oz/-/A-87654321?preselect=89012345"),
            ("https://www.ebay.com/itm/314159265358", "https://www.ebay.com/itm/314159265358?var=612345678901&mkevt=1"),
            ("https://www.zara.com/us/en/wool-coat-p01234567.html", "https://www.zara.com/us/en/wool-coat-p01234567.html?v1=301234567"),
            ("https://www.ulta.com/p/lip-sleeping-mask-pimprod2001234", "https://www.ulta.com/p/lip-sleeping-mask-pimprod2001234?sku=2501234"),
            ("https://www.wayfair.com/furniture/pdp/sofa-w001234.html", "https://www.wayfair.com/furniture/pdp/sofa-w001234.html?piid=56789"),
            ("https://shop.lululemon.com/p/womens-leggings/Align-Pant/_/prod2020012", "https://shop.lululemon.com/p/womens-leggings/Align-Pant/_/prod2020012?color=0001&sz=6"),
        ]
        for (canonical, page) in cases {
            #expect(ShopLink.namesAnotherVariant(canonical: URL(string: canonical), page: URL(string: page)), "\(page)")
        }
        #expect(ShopLink.variantID(in: URL(string: "https://www.target.com/p/x/-/A-1?preselect=89012345")) == "89012345")
        #expect(ShopLink.variantID(in: URL(string: "https://www.ebay.com/itm/1?mkevt=1")) == nil)
    }

    @Test func picturesAreLoadedOverHTTPS() {
        #expect(PageText.secureImage("http://us.laneige.com/cdn/shop/files/a.jpg") == "https://us.laneige.com/cdn/shop/files/a.jpg")
        #expect(PageText.secureImage("//img.ltwebstatic.com/a.jpg") == "https://img.ltwebstatic.com/a.jpg")
        #expect(PageText.secureImage("https://example.com/a.jpg") == "https://example.com/a.jpg")
        let file = URL(fileURLWithPath: "/tmp/a.jpg")
        #expect(PageText.secureImage(file) == file)
    }
}
