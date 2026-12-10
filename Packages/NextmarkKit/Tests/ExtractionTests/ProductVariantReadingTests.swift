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

/// The variant saved, read where each shop says it: Shopify's product data, schema.org,
/// Amazon's choices, Sephora's own data and its app's words.
struct ProductVariantReadingTests {
    @Test func amazonsChosenValuesAreItsVariant() {
        let inline = """
            <div id="inline-twister-row-style_name"><span class="a-color-secondary">Style:</span>
            <span id="inline-twister-expanded-dimension-text-style_name" class="a-size-base a-text-bold">Acai Mango</span></div>
            <div id="inline-twister-row-size_name">
            <span id="inline-twister-expanded-dimension-text-size_name" class="a-size-base">0.7 Ounce (Pack of 1)</span></div>
            """
        #expect(AmazonVariant.selected(inHTML: inline) == "Acai Mango · 0.7 Ounce (Pack of 1)")
        let classic = """
            <div id="variation_color_name" class="a-section"><div class="a-row">
            <label class="a-form-label">Color: </label><span class="selection"> Berry </span></div></div>
            <div id="variation_size_name"><label>Size:</label><span class="selection">Select</span></div>
            """
        #expect(AmazonVariant.selected(inHTML: classic) == "Berry")
        #expect(AmazonVariant.selected(inHTML: "<html><body>No choices</body></html>") == nil)
    }

    @Test func anAmazonPagesVariantIsSavedWithItsProduct() throws {
        let html = """
            <html><head><title>LANEIGE Lip Sleeping Mask</title>
            <script type="application/ld+json">{"@type": "Product", "name": "LANEIGE Lip Sleeping Mask",
             "offers": {"@type": "Offer", "price": "24.00", "priceCurrency": "USD"}}</script></head>
            <body><span id="inline-twister-expanded-dimension-text-style_name">Acai Mango</span></body></html>
            """
        let page = try #require(URL(string: "https://www.amazon.com/dp/B0D1ACAIMG?psc=1"))
        #expect(ItemExtractor.extraction(fromHTML: html, baseURL: page).structured?.fields.product?.variant == "Acai Mango")
        // Another shop's page with the same element: not read.
        let other = try #require(URL(string: "https://shop.example.com/p/1"))
        #expect(ItemExtractor.extraction(fromHTML: html, baseURL: other).structured?.fields.product?.variant == nil)
    }

    @Test func aShopifyVariantsChoicesAreItsVariant() throws {
        let data = """
            {"title": "Lip Sleeping Mask", "variants": [
              {"id": 1, "title": "Default Title", "name": "Lip Sleeping Mask", "price": 2400, "options": ["Default Title"]},
              {"id": 2, "title": "Berry / 0.7 oz", "name": "Lip Sleeping Mask - Berry / 0.7 oz", "price": 2400,
               "options": ["Berry", "0.7 oz"]},
              {"id": 3, "title": "Gummy Bear", "name": "Lip Sleeping Mask - Gummy Bear", "price": 2600}
            ]}
            """
        func variant(_ id: Int) -> String? {
            let link = URL(string: "https://us.laneige.com/products/lip-sleeping-mask?variant=\(id)")
            return ShopifyProduct.variant(named: link, inData: Data(data.utf8))?.variant
        }
        #expect(variant(1) == nil)
        #expect(variant(2) == "Berry · 0.7 oz")
        // No options given: its title says them.
        #expect(variant(3) == "Gummy Bear")
    }

    @Test func aChosenVariantsColourAndSizeAreItsVariant() {
        let json = """
            {"@type": "ProductGroup", "name": "Wool Coat", "variesBy": ["color", "size"],
             "hasVariant": [
               {"@type": "Product", "sku": "C-BLK-M", "color": "Black", "size": "M",
                "offers": {"@type": "Offer", "price": "120", "priceCurrency": "USD"}},
               {"@type": "Product", "sku": "C-NVY-L", "color": "Navy", "size": {"@type": "SizeSpecification", "name": "L"},
                "offers": {"@type": "Offer", "price": "130", "priceCurrency": "USD"}}
             ]}
            """
        let chosen = SchemaOrg.structuredData(fromJSONLD: [json], page: URL(string: "https://shop.example.com/coat?skuId=C-NVY-L"))?
            .fields.product
        #expect(chosen?.variant == "Navy · L")
        #expect(chosen?.price == 130)
        // None chosen: a group's colour or size isn't any one variant's.
        let plain = SchemaOrg.structuredData(fromJSONLD: [json], page: URL(string: "https://shop.example.com/coat"))?.fields.product
        #expect(plain?.variant == nil)
        // A product of its own says its colour.
        let single = #"{"@type": "Product", "name": "Mug", "color": "Sage", "offers": {"price": "18"}}"#
        #expect(SchemaOrg.structuredData(fromJSONLD: [single])?.fields.product?.variant == "Sage")
    }

    @Test func sephorasSKUGivesItsShadeAndSize() throws {
        let html = """
            <html><head><title>Lip Sleeping Mask | Sephora</title>
            <script type="application/ld+json">{"@type": "Product", "name": "Lip Sleeping Mask",
             "offers": {"@type": "Offer", "price": "24.00", "priceCurrency": "USD"}}</script>
            <script id="linkStore" type="text/json">
            {"page": {"product": {"regularChildSkus": [
              {"skuId": "2289209", "variationValue": "Berry", "size": "0.7 oz/ 20 g", "listPrice": "$24.00"},
              {"skuId": "2620411", "variationValue": "Strawberry Shortcake", "size": "0.7 oz/ 20 g", "listPrice": "$24.00"}
            ]}}}
            </script></head><body></body></html>
            """
        let page = try #require(URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652?skuId=2620411"))
        let extraction = ShopVariant.choosing(
            sharedIn: nil, html: html, page: page, extraction: ItemExtractor.extraction(fromHTML: html, baseURL: page)
        )
        #expect(extraction.structured?.fields.product?.variant == "Strawberry Shortcake · 0.7 oz/ 20 g")
    }

    /// Sephora turns the fetch away: the shade its app named is still the variant.
    @Test func aShadeNamedBySephorasAppIsItsVariant() async throws {
        let link = try #require(URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652"))
        let text = "Check out this product at Sephora.com - LANEIGE Lip Sleeping Mask - Berry \(link.absoluteString)"
        let fetcher = FakeFetcher { url in
            FetchedResource(data: Data("Access Denied".utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url, statusCode: 403)
        }
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil, placeNamer: nil)
            .extract(ExtractionInput(kind: .link, url: link, text: text))
        #expect(extraction.structured?.fields.product?.variant == "Berry")
    }

    /// Saved from Safari: the variant the page showed chosen.
    @Test func theVariantSafariSawChosenIsKept() async throws {
        let link = try #require(URL(string: "https://www.amazon.com/dp/B0D1ACAIMG?th=1&psc=1"))
        let page = PageContext(
            excerpt: "LANEIGE Lip Sleeping Mask",
            jsonLD: [#"{"@type": "Product", "name": "LANEIGE Lip Sleeping Mask", "offers": {"price": "24", "priceCurrency": "USD"}}"#],
            meta: ["laterwise:variant": "Acai Mango · 0.7 Ounce"]
        )
        let extraction = try await ItemExtractor(fetcher: FakeFetcher.html("<html></html>"), imageAnalyzer: nil, placeNamer: nil)
            .extract(ExtractionInput(kind: .link, url: link, pageContext: page))
        #expect(extraction.structured?.fields.product?.variant == "Acai Mango · 0.7 Ounce")
    }
}

/// Saved from Safari after another variant was picked, with the page's data still the
/// first variant's: the address is read afresh, or the price shown is kept.
struct StaleVariantTests {
    static let link = URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652?skuId=2620411")!
    static let stale = PageContext(
        excerpt: "Lip Sleeping Mask",
        jsonLD: [#"{"@type": "Product", "name": "Lip Sleeping Mask", "offers": {"@type": "Offer", "sku": "2289209", "price": "24.00", "priceCurrency": "USD"}}"#],
        meta: ["laterwise:price": "$19.20", "laterwise:currency": "USD"]
    )

    @Test func dataThatDoesntNameTheChosenVariantIsKnown() {
        #expect(SchemaOrg.missesVariant(of: Self.link, inJSONLD: Self.stale.jsonLD))
        let named = #"{"@type": "Product", "name": "Lip Sleeping Mask", "offers": [{"sku": "2289209", "price": "24"}, {"sku": "2620411", "price": "19.20"}]}"#
        #expect(!SchemaOrg.missesVariant(of: Self.link, inJSONLD: [named]))
        // No variant in the address, or no product in the data: nothing to say.
        #expect(!SchemaOrg.missesVariant(of: URL(string: "https://www.sephora.com/product/lip-sleeping-mask-P420652"), inJSONLD: Self.stale.jsonLD))
        #expect(!SchemaOrg.missesVariant(of: Self.link, inJSONLD: []))
    }

    @Test func theChosenVariantIsReadAfresh() async throws {
        let fresh = """
            <html><head><title>Lip Sleeping Mask | Sephora</title>
            <script type="application/ld+json">{"@type": "Product", "name": "Lip Sleeping Mask", "color": "Strawberry Shortcake",
             "image": "https://www.sephora.com/productimages/sku/s2620411-main-zoom.jpg",
             "offers": {"@type": "Offer", "sku": "2620411", "price": "18.00", "priceCurrency": "USD"}}</script>
            </head><body></body></html>
            """
        let fetcher = FakeFetcher.html(fresh)
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil, placeNamer: nil)
            .extract(ExtractionInput(kind: .link, url: Self.link, pageContext: Self.stale))
        let product = try #require(extraction.structured?.fields.product)
        #expect(product.price == 18)
        #expect(product.variant == "Strawberry Shortcake")
        #expect(product.imageURL == "https://www.sephora.com/productimages/sku/s2620411-main-zoom.jpg")
        #expect(fetcher.requests == [Self.link])
    }

    @Test func turnedAwayThePriceShownIsKept() async throws {
        let extraction = try await ItemExtractor(fetcher: FakeFetcher.html("Access Denied", status: 403), imageAnalyzer: nil, placeNamer: nil)
            .extract(ExtractionInput(kind: .link, url: Self.link, pageContext: Self.stale))
        let product = try #require(extraction.structured?.fields.product)
        #expect(product.price == 19.2)
        #expect(product.origin == .shown)
    }

    /// Data that names the variant chosen is Safari's, as it was: no request.
    @Test func dataNamingTheVariantNeedsNoRequest() async throws {
        var page = Self.stale
        page.jsonLD = [#"{"@type": "Product", "name": "Lip Sleeping Mask", "offers": [{"sku": "2289209", "price": "24"}, {"sku": "2620411", "price": "19.20", "priceCurrency": "USD"}]}"#]
        let fetcher = FakeFetcher.html("<html></html>")
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil, placeNamer: nil)
            .extract(ExtractionInput(kind: .link, url: Self.link, pageContext: page))
        #expect(extraction.structured?.fields.product?.price == 19.2)
        #expect(fetcher.requests.isEmpty)
    }
}
