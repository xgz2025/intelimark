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

/// What people save, from where (Docs/save_types.md): the item each save becomes.
struct ScenarioTests {
    func extract(_ input: ExtractionInput, html: String = "<html><head><title>Page</title></head><body></body></html>") async throws -> Extraction {
        try await ItemExtractor(fetcher: FakeFetcher.html(html), imageAnalyzer: nil).extract(input)
    }

    func page(_ meta: [String: String], jsonLD: [String] = [], excerpt: String = "Some words on the page, long enough to read.") -> PageContext {
        PageContext(excerpt: excerpt, jsonLD: jsonLD, meta: meta)
    }

    // MARK: Shops in the US

    @Test func amazonFromSafariHasThePriceItShows() async throws {
        let extraction = try await extract(ExtractionInput(
            kind: .link, url: URL(string: "https://www.amazon.com/dp/B0ABC12345"),
            pageContext: page(["og:title": "HydroJug Ease2o 32oz", "laterwise:price": "$39.99", "laterwise:priceSource": "selector"])
        ))
        let product = try #require(extraction.typedFields?.product)
        #expect(product.price == 39.99)
        #expect(product.currency == "USD")
        #expect(product.origin == .page)
    }

    /// Amazon's phone page has no "og:title": the product is named as the page shows it.
    @Test func amazonsPhonePageFromSafariIsNamedAsItShowsIt() async throws {
        let extraction = try await extract(ExtractionInput(
            kind: .link, url: URL(string: "https://www.amazon.com/dp/B0ABC12345"),
            pageContext: page([
                "laterwise:name": "HydroJug Ease2o 32oz Insulated Water Bottle", "laterwise:price": "$39.99", "laterwise:priceSource": "selector",
            ])
        ))
        let product = try #require(extraction.typedFields?.product)
        #expect(product.name == "HydroJug Ease2o 32oz Insulated Water Bottle")
        #expect(product.price == 39.99)
    }

    /// Amazon's pages have no "og:image": the picture the page shows is the item's.
    @Test func amazonFromSafariHasThePictureItShows() async throws {
        let picture = "https://m.media-amazon.com/images/I/61abcDEF+gL._AC_SL1500_.jpg"
        let extraction = try await extract(ExtractionInput(
            kind: .link, url: URL(string: "https://www.amazon.com/dp/B0ABC12345"),
            pageContext: page([
                "laterwise:name": "HydroJug Ease2o 32oz", "laterwise:price": "$39.99", "laterwise:priceSource": "selector",
                "laterwise:image": picture,
            ])
        ))
        #expect(extraction.heroImageURL?.absoluteString == picture)
        #expect(extraction.typedFields?.product?.imageURL == picture)
    }

    @Test func ebayFromItsAppHasThePageDataAndDescription() async throws {
        let html = """
            <html><head><title>HydroJug ease2o 32 oz | eBay</title>
            <meta name="description" content="Find many great new & used options for HydroJug ease2o 32 oz Water Bottle.">
            <script type="application/ld+json">{"@context":"https://schema.org","@type":"Product","name":"HydroJug ease2o 32 oz",
            "offers":{"@type":"Offer","price":"55.00","priceCurrency":"USD"}}</script></head>
            <body><a href="#main">Skip to main content</a><p>Hi! Sign in or register</p><main><p>Brown leopard print.</p></main></body></html>
            """
        let extraction = try await extract(
            ExtractionInput(kind: .link, url: URL(string: "https://www.ebay.com/itm/366518668738"), text: "Check this out on eBay"), html: html
        )
        let product = try #require(extraction.typedFields?.product)
        #expect(product.price == 55)
        #expect(product.description == "Find many great new & used options for HydroJug ease2o 32 oz Water Bottle.")
        #expect(!(extraction.contentText ?? "").localizedCaseInsensitiveContains("skip to main content"))
    }

    @Test func walmartKeepsItsPriceInItsScripts() {
        let html = #"<script>window.__WML_REDUX_INITIAL_STATE__ = {"product":{"currentPrice":{"price":12.98,"priceString":"$12.98"}}}</script>"#
        #expect(ProductPage.embeddedPrice(inHTML: html, host: "www.walmart.com")?.price == 12.98)
    }

    // MARK: Shops in Europe

    @Test func zalandoStatesItsPriceInEuros() async throws {
        let html = """
            <html><head><title>Wool Coat | Zalando</title>
            <script type="application/ld+json">{"@context":"https://schema.org","@type":"Product","name":"Wool Coat","offers":{"price":"129.95","priceCurrency":"EUR"}}</script>
            </head><body></body></html>
            """
        let product = try #require(try await extract(ExtractionInput(kind: .link, url: URL(string: "https://www.zalando.de/coat.html")), html: html)
            .typedFields?.product)
        #expect(product.price == 129.95)
        #expect(product.currency == "EUR")
    }

    @Test func amazonGermanyShowsItsPriceTheGermanWay() throws {
        let product = try #require(ProductPage.product(
            tags: ["laterwise:price": "29,99 €", "laterwise:priceSource": "selector"], title: "Kaffeemühle",
            description: nil, imageURL: nil, siteName: "Amazon.de"
        ))
        #expect(product.price == 29.99)
        #expect(product.currency == "EUR")
    }

    // MARK: Shops in China

    @Test func taobaoAndJDSharesAreNamedProductsFromTheirShop() {
        let taobao = ProductPage.product(
            sharedText: "【淘宝】假一赔四 https://e.tb.cn/h.j146NQmaKjp4in7?tk=hivCTugojyy CA381 「【教育优惠】Apple/苹果 MacBook Air",
            url: URL(string: "https://e.tb.cn/h.j146NQmaKjp4in7?tk=hivCTugojyy"), siteName: nil
        )
        #expect(taobao?.name == "【教育优惠】Apple/苹果 MacBook Air")
        #expect(taobao?.store == "淘宝")
        #expect(taobao?.price == nil)
        let jd = ProductPage.product(
            sharedText: "【京东】https://3.cn/37LSEk-6?jkl=@R68mA3wP0K@ MF8335 「普利司通防爆轮胎 225/45R17」",
            url: URL(string: "https://3.cn/37LSEk-6"), siteName: nil
        )
        #expect(jd?.name == "普利司通防爆轮胎 225/45R17")
        #expect(jd?.store == "京东")
    }

    @Test func aSignInWallIsNotTheItem() async throws {
        let html = "<html><head><title>登录</title></head><body><p>请登录后查看商品详情</p></body></html>"
        let extraction = try await extract(
            ExtractionInput(kind: .link, url: URL(string: "https://mobile.yangkeduo.com/goods1.html?ps=gVee5uRS1v")), html: html
        )
        #expect(extraction.title == nil)
        #expect(extraction.contentText == nil)
    }

    @Test func jdShowsPricesInYuan() throws {
        let product = try #require(ProductPage.product(
            tags: ["laterwise:price": "¥1,299.00", "laterwise:currency": "CNY", "laterwise:priceSource": "selector"],
            title: "普利司通", description: nil, imageURL: nil, siteName: "京东"
        ))
        #expect(product.price == 1299)
        #expect(product.currency == "CNY")
    }

    // MARK: Any web page

    @Test func aPageIsDescribedAsASearchResultDescribesIt() async throws {
        let extraction = try await extract(ExtractionInput(
            kind: .link, url: URL(string: "https://www.veloworkspaces.com/laterwise/"),
            pageContext: page(
                ["og:title": "Laterwise", "description": "Laterwise is a home for the links, screenshots, PDFs and passages you mean to come back to."],
                excerpt: "Laterwise\nComing soon\nFOR IPHONE, IPAD AND MAC\nSave with purpose."
            )
        ))
        #expect(extraction.typedFields?.pageDescription
            == "Laterwise is a home for the links, screenshots, PDFs and passages you mean to come back to.")
        #expect(extraction.typedFields?.product == nil)
    }
}
