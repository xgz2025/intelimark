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
@testable import Extraction

/// A variant chosen in a shop's app or page is saved as itself: its own link, price and
/// picture, not the shop's default variant's. And a picture the page gives over plain
/// http (a Shopify shop's) is loaded over https.
struct ShopVariantTests {
    // MARK: Amazon

    /// Amazon's page for every variant names its main one (Berry) as canonical.
    static let amazonVariantPage = """
        <html><head><title>Amazon.com: LANEIGE Lip Sleeping Mask</title>
        <link rel="canonical" href="https://www.amazon.com/LANEIGE-Lip-Sleeping-Mask/dp/B07XXPHQZK">
        <meta property="og:image" content="https://m.media-amazon.com/images/I/acai-mango.jpg">
        </head><body><p>LANEIGE Lip Sleeping Mask, Acai Mango + Lip Topper Duo</p></body></html>
        """

    @Test func anAmazonShortLinkKeepsTheVariantItLedTo() async throws {
        let variant = try #require(URL(string: "https://www.amazon.com/dp/B0D1ACAIMG?th=1&psc=1"))
        // The app's short link (a.co) ends at the chosen variant's page.
        let fetcher = FakeFetcher { _ in
            FetchedResource(
                data: Data(Self.amazonVariantPage.utf8), mimeType: "text/html", textEncodingName: "utf-8",
                finalURL: variant, statusCode: 200
            )
        }
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: URL(string: "https://a.co/d/0by9psUg")))
        #expect(extraction.canonicalURL == variant)
        #expect(ShopLink.amazonASIN(extraction.canonicalURL) == "B0D1ACAIMG")
    }

    @Test func anAmazonPageNamingItselfKeepsItsCanonicalLink() throws {
        let page = try #require(URL(string: "https://www.amazon.com/dp/B07XXPHQZK?ref_=share"))
        let extraction = ItemExtractor.extraction(fromHTML: Self.amazonVariantPage, baseURL: page)
        #expect(extraction.canonicalURL == URL(string: "https://www.amazon.com/LANEIGE-Lip-Sleeping-Mask/dp/B07XXPHQZK"))
    }

    // MARK: Shopify

    /// A Shopify theme's page: `og:image` over plain http, every variant as an offer.
    static let shopifyPage = """
        <html><head><title>Lip Sleeping Mask Topper | LANEIGE US</title>
        <link rel="canonical" href="https://us.laneige.com/products/lip-sleeping-mask-topper">
        <meta property="og:image" content="http://us.laneige.com/cdn/shop/files/topper.jpg?v=1">
        <meta property="og:image:secure_url" content="https://us.laneige.com/cdn/shop/files/topper.jpg?v=1">
        <script type="application/ld+json">
        {"@context": "https://schema.org", "@type": "Product", "name": "Lip Sleeping Mask Topper",
         "image": ["//us.laneige.com/cdn/shop/files/topper.jpg?v=1"],
         "offers": [
           {"@type": "Offer", "price": "24.00", "priceCurrency": "USD",
            "url": "https://us.laneige.com/products/lip-sleeping-mask-topper?variant=50569510715444"},
           {"@type": "Offer", "price": "36.00", "priceCurrency": "USD",
            "url": "https://us.laneige.com/products/lip-sleeping-mask-topper?variant=50569510748212"}
         ]}
        </script>
        </head><body><p>Lip Sleeping Mask Topper</p></body></html>
        """

    @Test func aShopifyPicturePrefersItsSecureCopy() throws {
        let page = try #require(URL(string: "https://us.laneige.com/products/lip-sleeping-mask-topper"))
        let extraction = ItemExtractor.extraction(fromHTML: Self.shopifyPage, baseURL: page)
        #expect(extraction.heroImageURL == URL(string: "https://us.laneige.com/cdn/shop/files/topper.jpg?v=1"))
        #expect(extraction.structured?.fields.product?.imageURL == "https://us.laneige.com/cdn/shop/files/topper.jpg?v=1")
    }

    @Test func aPlainHTTPPictureIsLoadedOverHTTPS() {
        let html = #"<html><head><meta property="og:image" content="http://soldejaneiro.com/cdn/shop/files/cheirosa-62.jpg"></head></html>"#
        let metadata = HTMLParser.metadata(from: html, baseURL: URL(string: "https://soldejaneiro.com/products/cheirosa-62-hair-body-fragrance-mist"))
        #expect(metadata.imageURL == URL(string: "https://soldejaneiro.com/cdn/shop/files/cheirosa-62.jpg"))
    }

    @Test func aShopifyLinkTakesItsVariantsPrice() throws {
        let chosen = try #require(URL(string: "https://us.laneige.com/products/lip-sleeping-mask-topper?variant=50569510748212"))
        let extraction = ItemExtractor.extraction(fromHTML: Self.shopifyPage, baseURL: chosen)
        #expect(extraction.structured?.fields.product?.price == 36)
        // The variant's own link, not the product's.
        #expect(extraction.canonicalURL == chosen)

        let plain = try #require(URL(string: "https://us.laneige.com/products/lip-sleeping-mask-topper"))
        #expect(ItemExtractor.extraction(fromHTML: Self.shopifyPage, baseURL: plain).structured?.fields.product?.price == 24)
    }

    @Test func aProductGroupGivesTheChosenVariantsNamePriceAndPicture() throws {
        let json = """
            {"@context": "https://schema.org", "@type": "ProductGroup", "name": "Cheirosa 62 Hair & Body Fragrance Mist",
             "brand": {"@type": "Brand", "name": "Sol de Janeiro"},
             "image": "https://soldejaneiro.com/cdn/shop/files/mist.jpg",
             "hasVariant": [
               {"@type": "Product", "sku": "SDJ-90", "name": "Cheirosa 62 Mist - 90 mL",
                "image": "https://soldejaneiro.com/cdn/shop/files/mist-90.jpg",
                "offers": {"@type": "Offer", "price": "24.00", "priceCurrency": "USD",
                           "url": "https://soldejaneiro.com/products/cheirosa-62-hair-body-fragrance-mist?variant=111"}},
               {"@type": "Product", "sku": "SDJ-240", "name": "Cheirosa 62 Mist - 240 mL",
                "image": "http://soldejaneiro.com/cdn/shop/files/mist-240.jpg",
                "offers": {"@type": "Offer", "price": "38.00", "priceCurrency": "USD",
                           "url": "https://soldejaneiro.com/products/cheirosa-62-hair-body-fragrance-mist?variant=222"}}
             ]}
            """
        let chosen = SchemaOrg.structuredData(
            fromJSONLD: [json], page: URL(string: "https://soldejaneiro.com/products/cheirosa-62-hair-body-fragrance-mist?variant=222")
        )?.fields.product
        #expect(chosen?.name == "Cheirosa 62 Mist - 240 mL")
        #expect(chosen?.price == 38)
        #expect(chosen?.imageURL == "https://soldejaneiro.com/cdn/shop/files/mist-240.jpg")
        #expect(chosen?.brand == "Sol de Janeiro")

        // No variant named: the group's own name and picture, at its first variant's price.
        let plain = SchemaOrg.structuredData(fromJSONLD: [json], page: URL(string: "https://soldejaneiro.com/products/cheirosa-62-hair-body-fragrance-mist"))?
            .fields.product
        #expect(plain?.name == "Cheirosa 62 Hair & Body Fragrance Mist")
        #expect(plain?.price == 24)
        #expect(plain?.imageURL == "https://soldejaneiro.com/cdn/shop/files/mist.jpg")
    }

    // MARK: Shopify's product data

    /// What `/products/lip-sleeping-mask.js` says: every variant, in cents.
    static let shopifyData = """
        {"id": 8123, "title": "Lip Sleeping Mask", "handle": "lip-sleeping-mask", "vendor": "LANEIGE",
         "featured_image": "//us.laneige.com/cdn/shop/files/berry.jpg?v=1",
         "variants": [
           {"id": 50569510125620, "title": "Berry", "name": "Lip Sleeping Mask - Berry", "price": 2400, "available": true,
            "featured_image": {"src": "https://us.laneige.com/cdn/shop/files/berry.jpg?v=1"}},
           {"id": 47711788924980, "title": "Gummy Bear", "name": "Lip Sleeping Mask - Gummy Bear", "price": 2600, "available": false,
            "featured_image": {"src": "//us.laneige.com/cdn/shop/files/gummy.jpg?v=2"}}
         ]}
        """

    @Test func aShopifyLinksDataAddressIsItsProducts() {
        let link = URL(string: "https://us.laneige.com/products/lip-sleeping-mask?_su_rec=abc&_su_rec_id=x-1&variant=47711788924980")
        #expect(ShopifyProduct.dataURL(for: link)?.absoluteString == "https://us.laneige.com/products/lip-sleeping-mask.js")
        let underCollection = URL(string: "https://soldejaneiro.com/collections/mists/products/cheirosa-62-hair-body-fragrance-mist?variant=1")
        #expect(ShopifyProduct.dataURL(for: underCollection)?.absoluteString == "https://soldejaneiro.com/products/cheirosa-62-hair-body-fragrance-mist.js")
        // No variant named, or not a product's page.
        #expect(ShopifyProduct.dataURL(for: URL(string: "https://us.laneige.com/products/lip-sleeping-mask")) == nil)
        #expect(ShopifyProduct.dataURL(for: URL(string: "https://us.laneige.com/collections/lips?variant=1")) == nil)
    }

    @Test func aShopifyVariantIsReadFromItsData() throws {
        let link = URL(string: "https://us.laneige.com/products/lip-sleeping-mask?variant=47711788924980")
        let variant = try #require(ShopifyProduct.variant(named: link, inData: Data(Self.shopifyData.utf8)))
        #expect(variant.name == "Lip Sleeping Mask - Gummy Bear")
        #expect(variant.price == 26)
        #expect(variant.imageURL == "https://us.laneige.com/cdn/shop/files/gummy.jpg?v=2")
        #expect(variant.isAvailable == false)
        #expect(ShopifyProduct.variant(named: URL(string: "https://us.laneige.com/products/lip-sleeping-mask?variant=1"), inData: Data(Self.shopifyData.utf8)) == nil)
    }

    /// Saved from Safari after picking Gummy Bear on the page: what Safari read is still the
    /// default shade's (Berry's), as the page was first opened. The shade's own data wins.
    @Test func aShadePickedOnAShopifyPageIsSavedAsItself() async throws {
        let link = try #require(URL(string: "https://us.laneige.com/products/lip-sleeping-mask?_su_rec=abc&variant=47711788924980"))
        let fetcher = FakeFetcher { url in
            let body = url.path().hasSuffix(".js") ? Self.shopifyData : "<html></html>"
            let type = url.path().hasSuffix(".js") ? "application/javascript" : "text/html"
            return FetchedResource(data: Data(body.utf8), mimeType: type, textEncodingName: "utf-8", finalURL: url, statusCode: 200)
        }
        let page = PageContext(
            canonicalURL: URL(string: "https://us.laneige.com/products/lip-sleeping-mask"),
            excerpt: "Lip Sleeping Mask. A leave-on lip mask.",
            jsonLD: [#"{"@type": "Product", "name": "Lip Sleeping Mask", "image": "https://us.laneige.com/cdn/shop/files/berry.jpg", "offers": {"@type": "Offer", "price": "24.00", "priceCurrency": "USD"}}"#],
            meta: ["og:image": "http://us.laneige.com/cdn/shop/files/berry.jpg?v=1"]
        )
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil, placeNamer: nil)
            .extract(ExtractionInput(kind: .link, url: link, pageContext: page))
        let product = try #require(extraction.structured?.fields.product)
        #expect(product.price == 26)
        #expect(product.currency == "USD")
        #expect(product.name == "Lip Sleeping Mask - Gummy Bear")
        #expect(product.imageURL == "https://us.laneige.com/cdn/shop/files/gummy.jpg?v=2")
        #expect(extraction.heroImageURL?.absoluteString == "https://us.laneige.com/cdn/shop/files/gummy.jpg?v=2")
        #expect(fetcher.requests.map { $0.path() } == ["/products/lip-sleeping-mask.js"])
    }

    // MARK: Sephora's app

    /// Sephora's page: every shade in its own data, with its `skuId`, price and picture.
    static let sephoraPage = """
        <html><head><title>Lip Sleeping Mask | Sephora</title>
        <link rel="canonical" href="https://www.sephora.com/product/lip-sleeping-mask-P420652">
        <meta property="og:image" content="https://www.sephora.com/productimages/sku/s2289209-main-zoom.jpg">
        <script type="application/ld+json">
        {"@type": "Product", "name": "Lip Sleeping Mask", "brand": "LANEIGE",
         "offers": {"@type": "Offer", "price": "24.00", "priceCurrency": "USD"}}
        </script>
        <script id="linkStore" type="text/json" data-comp="PageJSON ">
        {"page": {"product": {"currentSku": {"skuId": "2289209", "variationValue": "Berry", "listPrice": "$24.00"},
         "regularChildSkus": [
           {"skuId": "2289209", "variationValue": "Berry", "listPrice": "$24.00",
            "skuImages": {"imageUrl": "https://www.sephora.com/productimages/sku/s2289209-main-zoom.jpg"}},
           {"skuId": "2620411", "variationValue": "Strawberry Shortcake", "listPrice": "$24.00", "salePrice": "$19.20",
            "skuImages": {"image250": "https://www.sephora.com/productimages/sku/s2620411-av-01-zoom.jpg",
                          "imageUrl": "https://www.sephora.com/productimages/sku/s2620411-main-zoom.jpg"}}
         ]}}}
        </script>
        </head><body><p>Lip Sleeping Mask</p></body></html>
        """

    @Test func aShadeSharedFromSephorasAppGetsItsOwnLinkPriceAndPicture() async throws {
        let link = try #require(URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652"))
        let text = "Check out this product at Sephora.com - LANEIGE Lip Sleeping Mask – Intense Hydration Lip Treatment with Vitamin C - Strawberry Shortcake \(link.absoluteString)"
        let extraction = try await ItemExtractor(fetcher: FakeFetcher.html(Self.sephoraPage), imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: link, text: text))
        #expect(extraction.canonicalURL?.absoluteString == "https://www.sephora.com/product/lip-sleeping-mask-P420652?skuId=2620411")
        let product = try #require(extraction.structured?.fields.product)
        #expect(product.price == 19.2)
        #expect(product.imageURL == "https://www.sephora.com/productimages/sku/s2620411-main-zoom.jpg")
        #expect(product.name == "Lip Sleeping Mask - Strawberry Shortcake")
        #expect(extraction.heroImageURL?.absoluteString == "https://www.sephora.com/productimages/sku/s2620411-main-zoom.jpg")
    }

    @Test func aShadeThePageDoesntListLeavesTheExtractionAsItWas() async throws {
        let link = try #require(URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652"))
        let text = "Check out this product at Sephora.com - LANEIGE Lip Sleeping Mask - Gummy Bear \(link.absoluteString)"
        let extraction = try await ItemExtractor(fetcher: FakeFetcher.html(Self.sephoraPage), imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: link, text: text))
        #expect(extraction.canonicalURL == link)
        #expect(extraction.structured?.fields.product?.price == 24)
    }

    @Test func aSKUInTheLinkPicksItsOffer() {
        let json = """
            {"@type": "Product", "name": "Lip Sleeping Mask",
             "offers": [{"@type": "Offer", "sku": "2289209", "price": "24", "priceCurrency": "USD"},
                        {"@type": "Offer", "sku": "2620411", "price": "18", "priceCurrency": "USD"}]}
            """
        let product = SchemaOrg.structuredData(
            fromJSONLD: [json], page: URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652?skuId=2620411")
        )?.fields.product
        #expect(product?.price == 18)
    }
}
