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

struct ProductPriceTests {
    /// The price script runs in three places; they must read prices the same way.
    @Test func thePriceScriptIsTheSameEverywhere() throws {
        let repository = URL(filePath: #filePath)
            .deletingLastPathComponent()      // ExtractionTests
            .deletingLastPathComponent()      // Tests
            .deletingLastPathComponent()      // NextmarkKit
            .deletingLastPathComponent()      // Packages
            .deletingLastPathComponent()      // repository
        func block(_ path: String, _ name: String = "laterwisePrice") throws -> String {
            let text = try String(contentsOf: repository.appending(path: path), encoding: .utf8)
            let start = try #require(text.range(of: "// BEGIN \(name)"))
            let end = try #require(text.range(of: "// END \(name)"))
            return String(text[start.lowerBound..<end.upperBound])
        }
        let canonical = try block("Extensions/Shared/ProductPrice.js")
        #expect(try block("Extensions/Share/Shared/PageCapture.js") == canonical)
        #expect(try block("Extensions/Safari/Resources/content.js") == canonical)
        // And the product's name as the page shows it, in Share and in the Safari extension.
        #expect(try block("Extensions/Share/Shared/PageCapture.js", "laterwiseShownName")
            == block("Extensions/Safari/Resources/content.js", "laterwiseShownName"))
        #expect(try block("Extensions/Share/Shared/PageCapture.js", "laterwiseShownImage")
            == block("Extensions/Safari/Resources/content.js", "laterwiseShownImage"))
        #expect(try block("Extensions/Share/Shared/PageCapture.js", "laterwiseShownVariant")
            == block("Extensions/Safari/Resources/content.js", "laterwiseShownVariant"))
    }

    /// Highlights are found and drawn alike in Safari and in the Reader (§5.13, O4).
    @Test func theHighlightScriptIsTheSameInSafariAndTheReader() throws {
        let repository = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func block(_ path: String, _ name: String = "laterwiseHighlights") throws -> String {
            let text = try String(contentsOf: repository.appending(path: path), encoding: .utf8)
            let start = try #require(text.range(of: "// BEGIN \(name)"))
            let end = try #require(text.range(of: "// END \(name)"))
            return String(text[start.lowerBound..<end.upperBound])
        }
        let canonical = try block("Extensions/Shared/Highlights.js")
        #expect(canonical.contains("function drawHighlights"))
        #expect(try block("Extensions/Safari/Resources/content.js") == canonical)
        // Formulas read on one line alike in Safari, the share sheet and the Reader.
        let math = try block("Extensions/Shared/Highlights.js", "laterwiseMathText")
        #expect(math.contains("function laterwiseMathLine"))
        #expect(try block("Extensions/Safari/Resources/content.js", "laterwiseMathText") == math)
        #expect(try block("Extensions/Share/Shared/PageCapture.js", "laterwiseMathText") == math)
    }

    /// JD draws its price as a picture: a picture of the page, read on the device, shows it.
    @Test func aPictureOfThePageGivesItsPrice() throws {
        let lines = [
            PagePictureReader.Line(text: "普利司通汽车轮胎2条245/45R18", height: 0.02, top: 0.1),
            PagePictureReader.Line(text: "¥1820.5", height: 0.035, top: 0.18),
            PagePictureReader.Line(text: "到手价 ¥1638.45", height: 0.04, top: 0.2),
            PagePictureReader.Line(text: "1元福利包抽PLUS年卡！¥1.00", height: 0.05, top: 0.25),
            PagePictureReader.Line(text: "领券满2000减200", height: 0.02, top: 0.26),
            PagePictureReader.Line(text: "免运费 ¥0.00", height: 0.015, top: 0.3),
        ]
        let reading = PagePictureReader.reading(of: lines)
        #expect(reading.price == ShownPrice(price: 1820.5, currency: "CNY", origin: .shown))
        #expect(reading.deal == ProductFields.Deal(price: 1638.45, label: "到手价"))
        #expect(PagePictureReader.reading(of: [PagePictureReader.Line(text: "¥2??89", height: 0.04, top: 0.2)]).price == nil)

        // JD's price element, its parts set apart: read together, in yuan.
        #expect(PagePictureReader.price(inElementText: ["¥ 1820", ".50"]) == ShownPrice(price: 1820.5, currency: "CNY", origin: .shown))
        // Its small sign misread: a line of only that and an amount, or one with cents, is the price.
        #expect(PagePictureReader.price(inElementText: ["·6989.00", "OK 5200", "400"]) == ShownPrice(price: 6989, currency: "CNY", origin: .shown))
        #expect(PagePictureReader.price(inElementText: ["OK 5200"]) == nil)
        // On the Mac, under the product's name, without cents (JD's desktop panel).
        #expect(PagePictureReader.price(inElementText: ["c Studio M5 Max", "", "·28239", "国补领后", "1000"])
            == ShownPrice(price: 28239, currency: "CNY", origin: .shown))
        // The large price (after the subsidy) before the full one set small: the large one.
        #expect(PagePictureReader.price(inElementText: ["c Studio M5 Max 64G 1T(18+40", "·28239", "国补领后价", "¥29739", "收藏"])
            == ShownPrice(price: 28239, currency: "CNY", origin: .shown))
        #expect(PagePictureReader.price(inElementText: ["c Studio M5 Max 64G", "·28239", "1마침", "国补领后价", "¥2", "领户 V15"])
            == ShownPrice(price: 28239, currency: "CNY", origin: .shown))
        // The next line's digits aren't the price's; its cents are.
        #expect(PagePictureReader.price(inElementText: ["$31.9", "1마격•"])?.price == 31.9)
        #expect(PagePictureReader.price(inElementText: ["¥1110 日常价"]) == ShownPrice(price: 1110, currency: "CNY", origin: .shown))
        // Cents on a line of their own aren't a price with a misread sign.
        #expect(PagePictureReader.price(inElementText: ["¥", "1820", ".50"]) == ShownPrice(price: 1820.5, currency: "CNY", origin: .shown))
        // A coupon in the picture isn't the price (JD's wallet: "立减40元").
        #expect(PagePictureReader.price(inElementText: ["30", "优惠券", "立减40元", "白条"]) == nil)

        // 多多买菜 links lead only to a page urging Pinduoduo's mini program.
        #expect(ShopLink.opensOnlyInApp(URL(string:
            "https://mobile.yangkeduo.com/ywgnpxpt.html?should_forward_type=1&goods_sn=EALTcA&_p_page=vgt_downgrade_share_landing"
        )))
        #expect(!ShopLink.opensOnlyInApp(URL(string: "https://mobile.yangkeduo.com/goods.html?ps=70qpoiXfER")))
        #expect(ProductPage.isJD(URL(string: "https://item.m.jd.com/product/5542832.html")))
        #expect(ProductPage.isJD(URL(string: "https://3.cn/381xL-iJ")))
        #expect(!ProductPage.isJD(URL(string: "https://www.jdsports.com/p/1")))

        // JD's page urging its app keeps the product's own link.
        let download = try #require(URL(string:
            "https://wqs.jd.com/downloadApp/download.html?union=800004087&yinliuhuanqi=https%3A%2F%2Fitem.m.jd.com%2Fproduct%2F10191681525018.html%3FstoreId%3D1000049115&channel=7174043"
        ))
        #expect(ProductPage.productLink(behind: download)?.absoluteString == "https://item.m.jd.com/product/10191681525018.html?storeId=1000049115")
        #expect(ProductPage.productLink(behind: URL(string: "https://item.m.jd.com/product/1.html")) == nil)
    }

    /// Where the person tapped a shop's price is kept by the page's host, for this device.
    @Test func aPickedPriceSpotIsKeptByShop() throws {
        let suite = "PriceSpotsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let spots = PriceSpots(defaults: defaults)
        #expect(spots.spot(forHost: "item.m.jd.com") == nil)
        spots.remember("#priceWrap > span.price", forHost: "item.m.JD.com")
        spots.remember("span.enable-select", forHost: "mobile.yangkeduo.com")
        #expect(spots.spot(forHost: "item.m.jd.com") == "#priceWrap > span.price")
        #expect(spots.spot(forHost: "mobile.yangkeduo.com") == "span.enable-select")
        #expect(spots.spot(forHost: "item.jd.com") == nil)
        // Nothing to keep: the old spot stays.
        spots.remember("  ", forHost: "item.m.jd.com")
        #expect(spots.spot(forHost: "item.m.jd.com") == "#priceWrap > span.price")
    }

    /// Chinese shops label a lower price on a condition: kept beside the price, in their words.
    @Test func labelledDealsAreFoundBelowThePrice() throws {
        let jd = "¥26124.00\n领国家补贴减￥1500\n国补后 ¥24,624.00\n到手价 ¥25,999"
        let deal = try #require(PriceText.deal(in: jd, below: 26124))
        #expect(deal == ProductFields.Deal(price: 24624, label: "国补后"))
        #expect(PriceText.deal(in: "券后价：299 原价 359", below: 359) == ProductFields.Deal(price: 299, label: "券后价"))
        // Not below the price, or absurdly below it (a coupon's own amount): no deal.
        #expect(PriceText.deal(in: "到手价 ¥26124", below: 26124) == nil)
        #expect(PriceText.deal(in: "券后 ¥5", below: 26124) == nil)
        #expect(PriceText.deal(in: "Free shipping on orders over $35", below: 20) == nil)
    }

    /// Taobao's share link ends up at an address that carries the price it was shared at.
    @Test func taobaoLinksCarryTheirPrice() throws {
        let shared = try #require(URL(string:
            "https://h5.m.taobao.com/awp/core/detail.htm?id=1032432050613&sourceType=item&price=9999&suid=B0E3A237&un_site=0"
        ))
        let price = try #require(ProductPage.linkPrice(in: shared))
        #expect(price.price == 9999)
        #expect(price.currency == "CNY")
        #expect(price.origin == .shown)
        #expect(ProductPage.linkPrice(in: URL(string: "https://detail.tmall.com/item.htm?id=1&price=29.9")!)?.price == 29.9)

        // Not a price: a range, none, or another shop's parameter.
        #expect(ProductPage.linkPrice(in: URL(string: "https://h5.m.taobao.com/awp/core/detail.htm?id=1&price=29.9-39.9")!) == nil)
        #expect(ProductPage.linkPrice(in: URL(string: "https://h5.m.taobao.com/awp/core/detail.htm?id=1")!) == nil)
        #expect(ProductPage.linkPrice(in: URL(string: "https://www.example.com/item?price=12")!) == nil)
        #expect(ProductPage.linkPrice(in: URL(string: "https://nottaobao.com/item?price=12")!) == nil)
    }

    @Test func aShownPriceMakesAProductWhenNoTagStatesOne() throws {
        let fromElement = try #require(ProductPage.product(
            tags: ["laterwise:price": "$1,299.99", "laterwise:priceSource": "selector"],
            title: "Wool Coat", description: nil, imageURL: nil, siteName: "Amazon"
        ))
        #expect(fromElement.price == 1299.99)
        #expect(fromElement.currency == "USD")
        #expect(fromElement.origin == .page)

        let fromLayout = try #require(ProductPage.product(
            tags: ["laterwise:price": "29,90 €", "laterwise:priceSource": "visible"],
            title: "Coat", description: nil, imageURL: nil, siteName: nil
        ))
        #expect(fromLayout.price == 29.9)
        #expect(fromLayout.currency == "EUR")
        #expect(fromLayout.origin == .shown)

        // A tag that states the price wins over what the page shows.
        let tagged = try #require(ProductPage.product(
            tags: ["product:price:amount": "25.00", "product:price:currency": "USD", "laterwise:price": "$19.99"],
            title: "Coat", description: nil, imageURL: nil, siteName: nil
        ))
        #expect(tagged.price == 25)
    }

    @Test func readsThePriceAShopKeepsInItsScripts() throws {
        let target = """
            <html><head><title>Wool Coat : Target</title></head><body><div id="root"></div>
            <script>window.__TGT_DATA__ = JSON.parse("{\\"product\\":{\\"price\\":{\\"current_retail\\":49.99,\\"formatted_current_price\\":\\"$49.99\\"}}}")</script>
            </body></html>
            """
        let product = try #require(
            ItemExtractor.extraction(fromHTML: target, baseURL: URL(string: "https://www.target.com/p/coat/-/A-123")!).typedFields?.product
        )
        #expect(product.price == 49.99)
        #expect(product.currency == "USD")
        #expect(product.origin == .page)

        let shein = #"<script>var productIntroData = {"retailPrice":{"amountWithSymbol":"$20.00"},"salePrice":{"amount":"12.49","amountWithSymbol":"\u002412.49"}}</script>"#
        let read = try #require(ProductPage.embeddedPrice(inHTML: shein, host: "us.shein.com"))
        #expect(read.price == 12.49)
        // Another shop's page isn't read for these keys.
        #expect(ProductPage.embeddedPrice(inHTML: shein, host: "example.com") == nil)
    }

    @Test func shopsAreKnownByTheirWholeName() {
        #expect(ProductPage.isShop(URL(string: "https://www.amazon.co.jp/dp/B0ABC12345")))
        #expect(ProductPage.isShop(URL(string: "https://a.co/d/abc")))
        #expect(ProductPage.isShop(URL(string: "https://e.tb.cn/h.abc")))
        #expect(ProductPage.isShop(URL(string: "https://mobile.yangkeduo.com/goods1.html")))
        #expect(!ProductPage.isShop(URL(string: "https://www.canva.com/design")))
        #expect(!ProductPage.isShop(URL(string: "https://www.lotto.de/")))
        #expect(!ProductPage.isShop(URL(string: "http://xhslink.com/a/AbC123")))
        // Apple's store is a shop; its maps, music and app pages aren't.
        #expect(ProductPage.isShop(URL(string: "https://www.apple.com/shop/buy-mac/macbook-pro")))
        #expect(!ProductPage.isShop(URL(string: "https://maps.apple.com/place?address=Shanghai&name=IFC%20Mall")))
        #expect(!ProductPage.isShop(URL(string: "https://music.apple.com/cn/album/1")))
        #expect(!ProductPage.isShop(URL(string: "https://apps.apple.com/cn/app/id1")))
        // Apple's research and newsroom are to read.
        #expect(!ProductPage.isShop(URL(string: "https://machinelearning.apple.com/research/mlx-distributed-inference")))
        #expect(!ProductPage.isShop(URL(string: "https://www.apple.com/newsroom/2026/10/a-story/")))
        #expect(ProductPage.isShop(URL(string: "https://www.apple.com.cn/shop/buy-iphone")))
        #expect(ProductPage.isShop(URL(string: "https://www.next.co.uk/style/st123456/k12345")))
        #expect(!ProductPage.isShop(URL(string: "https://nextjs.org/docs")))
    }

    /// Bot protection's pages, which no answer gets past, aren't a sign-in to offer.
    @Test func blockPagesAreKnownByTheirTitle() {
        #expect(PageText.isBlockPage(title: "Access Denied"))
        #expect(PageText.isBlockPage(title: "Attention Required! | Cloudflare"))
        #expect(!PageText.isBlockPage(title: "Sign in"))
        #expect(!PageText.isBlockPage(title: "Access Denied: a thriller in paperback"))
    }

    /// Pinduoduo and Taobao show a browser that isn't signed in only their own name:
    /// that title and description aren't the product's.
    @Test func aShopPageThatNamesOnlyTheShopSaysNothing() throws {
        #expect(ProductPage.namesOnlyTheShop("拼多多"))
        #expect(ProductPage.namesOnlyTheShop("拼多多 - 拼多多商城"))
        #expect(ProductPage.namesOnlyTheShop("商品详情页"))
        #expect(ProductPage.namesOnlyTheShop("京东(JD.COM)"))
        #expect(ProductPage.namesOnlyTheShop("京东(JD.COM)-正品低价、品质保障、配送及时、轻松购物！"))
        #expect(!ProductPage.namesOnlyTheShop("MacBook Pro M5 1T 深空黑 - 京东"))
        #expect(!ProductPage.namesOnlyTheShop(nil))

        let html = """
            <html><head><title>拼多多</title>
            <meta name="description" content="拼多多是国内主流的手机购物APP，成立于2015年9月，用户通过发起和朋友、家人、邻居等的拼团，以更低的价格拼团购买优质商品。">
            </head><body><div id="app"></div></body></html>
            """
        let page = ItemExtractor.extraction(fromHTML: html, baseURL: URL(string: "https://mobile.yangkeduo.com/goods.html?ps=abc")!)
        #expect(page.title == nil)
        #expect(page.pageDescription == nil)
        #expect(page.siteName == "拼多多")

        // JD's home page, where it sends a request that isn't signed in: its name, not its slogan.
        let home = """
            <html><head><title>京东(JD.COM)-正品低价、品质保障、配送及时、轻松购物！</title>
            <meta name="description" content="京东JD.COM-专业的综合网上购物商城，为您提供正品低价的购物选择、优质便捷的服务体验。">
            </head><body><p>家用电器 手机 运营商 数码 电脑 办公</p></body></html>
            """
        let jd = ItemExtractor.extraction(fromHTML: home, baseURL: URL(string: "https://www.jd.com/")!)
        #expect(jd.title == nil)
        #expect(jd.pageDescription == nil)
        #expect(jd.siteName == "京东(JD.COM)")
        #expect(PageText.isShopBlurb("京东JD.COM-专业的综合网上购物商城，为您提供正品低价的购物选择。"))
        #expect(!PageText.isShopBlurb("Apple Mac Studio M5 Max 64G 1T 台式机"))

        // The same title on a page that isn't a shop's is kept.
        let other = ItemExtractor.extraction(fromHTML: html, baseURL: URL(string: "https://news.example.com/pdd")!)
        #expect(other.title == "拼多多")
    }

    /// Cdiscount writes the cents after the euro sign: "21€90" is €21.90, not €90.
    @Test func centsAfterTheEuroSign() throws {
        let read = try #require(PriceText.find(in: "21€90"))
        #expect(read.0 == 21.9 && read.1 == "EUR")
        #expect(PriceText.find(in: "21 €90")?.0 == 21.9)
        #expect(PriceText.find(in: "1 299€99")?.0 == 1299.99)
        #expect(PriceText.find(in: "Prix 21€90 au lieu de 29€99")?.0 == 21.9)
        // The sign before the amount, or after it, as everywhere.
        #expect(PriceText.find(in: "€90")?.0 == 90)
        #expect(PriceText.find(in: "19,99 €")?.0 == 19.99)
    }

    /// Shein writes its pictures' addresses without a scheme ("//img.ltwebstatic.com/…").
    @Test func aPictureWithoutASchemeIsHTTPS() {
        #expect(SchemaOrg.imageURL("//img.ltwebstatic.com/a.jpg") == "https://img.ltwebstatic.com/a.jpg")
        #expect(SchemaOrg.imageURL(["https://img.example.com/b.jpg"]) == "https://img.example.com/b.jpg")
        #expect(SchemaOrg.imageURL("/relative.jpg") == nil)
    }

    @Test func readsWhatThePriceScriptReturns() throws {
        let price = try #require(ShownPrice(script: ["price": "US$15.49", "currency": NSNull(), "source": "visible"] as [String: Any]))
        #expect(price == ShownPrice(price: 15.49, currency: "USD", origin: .shown))
        let coded = try #require(ShownPrice(script: ["price": "299", "currency": "cny", "source": "selector"]))
        #expect(coded == ShownPrice(price: 299, currency: "CNY", origin: .page))
        #expect(ShownPrice(script: nil) == nil)
        #expect(ShownPrice(script: ["price": "Free"]) == nil)
        // JD draws some digits as pictures: what's left isn't the price.
        #expect(ShownPrice(script: ["price": "¥2??89", "source": "visible"]) == nil)
    }

    @Test func listsEveryPriceInAScreenshotOnce() {
        let text = """
            Wool Coat
            List Price: $159.99
            Now $129.99 Save $30.00
            $129.99
            Ships in 2 days
            """
        let mentions = PriceText.all(in: text)
        #expect(mentions.map(\.price) == [159.99, 129.99, 30])
        #expect(mentions.first?.line == "List Price: $159.99")
        #expect(mentions.allSatisfy { $0.currency == "USD" })
        #expect(PriceText.all(in: "¥199 到手价 159元").map(\.price) == [199, 159])
    }

    /// JD's phone page sets the yuan (in an <em>) and the decimals (span.price_decimals)
    /// apart in its own font: each is read on its own, digits only, and put together, so
    /// nothing beside them joins the digits (¥1057.65, not 1057651).
    @Test func jdsYuanAndDecimalsReadApartMakeThePrice() {
        #expect(PagePictureReader.digits(inLines: ["¥1057"]) == "1057")
        #expect(PagePictureReader.digits(inLines: [".65"]) == "65")
        #expect(PagePictureReader.digits(inLines: ["65起"]) == nil)
        #expect(PagePictureReader.digits(inLines: []) == nil)
        #expect(PagePictureReader.price(yuan: "1057", decimals: "65")?.price == 1057.65)
        #expect(PagePictureReader.price(yuan: "1057", decimals: "65")?.currency == "CNY")
        #expect(PagePictureReader.price(yuan: "1057", decimals: "651") == nil)
        #expect(PagePictureReader.price(yuan: "", decimals: "65") == nil)
        // The whole read as one picture on a Chinese shop's page: a digit beside the price
        // that joined its decimals is dropped, the point being the decimal one.
        #expect(PagePictureReader.price(inElementText: ["¥1057.651"], yuan: true)?.price == 1057.65)
        #expect(PagePictureReader.price(inElementText: ["¥1057.65"], yuan: true)?.price == 1057.65)
    }
}
