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
import GRDB
import Model
@testable import Library

struct ProductTests {
    let now = Date(timeIntervalSince1970: 1_791_000_000)
    let database: LibraryDatabase
    let items: ItemRepository
    let groups: GroupRepository

    init() throws {
        database = try LibraryDatabase.inMemory()
        items = ItemRepository(database: database)
        groups = GroupRepository(database: database)
    }

    func product(_ name: String, price: Double, url: String) async throws -> String {
        var item = ItemRecord(
            envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: url), title: name), now: now
        )
        item.typedFields = TypedFields(product: ProductFields(name: name, price: price, currency: "USD", origin: .page))
        let record = item
        try await database.writer.write { db in try record.insert(db) }
        return item.id
    }

    @Test func checkedPricesBuildAHistoryFromTheSavedPrice() async throws {
        let id = try await product("Wool Coat", price: 120, url: "https://shop.example.com/coat")
        let before = try await items.recordPrice(99, currency: "USD", forItem: id, now: now.addingTimeInterval(86_400))
        #expect(before == 120)
        let product = try #require(try await items.item(id: id)?.typedFields?.product)
        #expect(product.price == 99)
        #expect(product.originalPrice == 120)
        #expect(product.priceHistory?.map(\.price) == [120, 99])
        #expect(product.changeSinceSaved == -21)
    }

    /// A Japanese shop's price kept as yuan ("￥" read as it) is yen: a check relabels it
    /// and keeps its history, and reads the page's "￥" as yen.
    @Test func aJapaneseShopsPriceIsInYen() async throws {
        let id = try await product("iPhone 18 Pro", price: 179_800, url: "https://www.amazon.co.jp/dp/B0HLQ8P3F9")
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id) else { return }
            item.typedFields?.product?.currency = "CNY"
            try item.update(db)
        }
        let before = try await items.recordPrice(169_800, currency: "CNY", forItem: id, now: now.addingTimeInterval(86_400))
        #expect(before == 179_800)
        let product = try #require(try await items.item(id: id)?.typedFields?.product)
        #expect(product.currency == "JPY")
        #expect(product.priceHistory?.map(\.price) == [179_800, 169_800])
    }

    /// Saved by Amazon's short link (its page out of reach): its "￥" is yen too.
    @Test func anAmazonShortLinksPriceIsInYen() async throws {
        let id = try await product("iPhone 18 Pro", price: 179_800, url: "https://amzn.asia/d/0abcDEF")
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id) else { return }
            item.typedFields?.product?.currency = "CNY"
            try item.update(db)
        }
        try await items.recordPrice(179_800, currency: "CNY", forItem: id, now: now.addingTimeInterval(86_400))
        #expect(try await items.item(id: id)?.typedFields?.product?.currency == "JPY")
    }

    @Test func aBrowsersDescriptionFillsOnlyAMissingOne() async throws {
        let id = try await product("Wool Coat", price: 120, url: "https://shop.example.com/coat")
        try await items.fillPageDescription("Find many great new & used options for Wool Coat at the best prices.", forItem: id, now: now)
        #expect(try await items.item(id: id)?.typedFields?.pageDescription?.hasPrefix("Find many great") == true)

        // The page's own, or the product's, stays.
        try await items.fillPageDescription("Another description that is long enough to keep.", forItem: id, now: now)
        #expect(try await items.item(id: id)?.typedFields?.pageDescription?.hasPrefix("Find many great") == true)

        // The shop's description of itself (its home page's) is replaced, and never kept.
        let jd = try await product("Mac Studio M5 Max", price: 28239, url: "https://item.jd.com/100312409573.html")
        try await items.fillPageDescription("京东JD.COM-专业的综合网上购物商城，为您提供正品低价的购物选择。", forItem: jd, now: now)
        #expect(try await items.item(id: jd)?.typedFields?.pageDescription == nil)
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: jd) else { return }
            item.typedFields?.pageDescription = "京东JD.COM-专业的综合网上购物商城，为您提供正品低价的购物选择。"
            try item.update(db)
        }
        try await items.fillPageDescription("Apple Mac Studio 台式机，M5 Max 芯片，64GB 统一内存，1TB 固态硬盘。", forItem: jd, now: now)
        #expect(try await items.item(id: jd)?.typedFields?.pageDescription?.hasPrefix("Apple Mac Studio") == true)

        // Too short to say anything: not kept.
        let lamp = try await product("Desk Lamp", price: 40, url: "https://shop.example.com/lamp")
        try await items.fillPageDescription("Lamp", forItem: lamp, now: now)
        #expect(try await items.item(id: lamp)?.typedFields?.pageDescription == nil)
    }

    /// A Pinduoduo or Taobao share names its item only by its link; the page's name replaces
    /// that, never a name the app or the person gave.
    @Test func aPagesNameReplacesOnlyAStandIn() async throws {
        let shared = try await product("e.tb.cn", price: 11999, url: "https://e.tb.cn/h.abc")
        try await items.fillProductName("Apple MacBook Air 13 M4", forItem: shared, now: now)
        let named = try #require(try await items.item(id: shared))
        #expect(named.typedFields?.product?.name == "Apple MacBook Air 13 M4")

        let given = try await product("Apple2026款MacBookAir", price: 11999, url: "https://e.tb.cn/h.def")
        try await items.fillProductName("Apple MacBook Air 13 M4", forItem: given, now: now)
        #expect(try await items.item(id: given)?.typedFields?.product?.name == "Apple2026款MacBookAir")

        // JD's home page's title, where the link led a request that wasn't signed in.
        let slogan = try await product("京东(JD.COM)-正品低价、品质保障、配送及时、轻松购物！", price: 999, url: "https://item.jd.com/1.html")
        try await items.fillProductName("Apple Mac Studio M5 Max 64G 1T 台式机", forItem: slogan, now: now)
        let renamed = try #require(try await items.item(id: slogan))
        #expect(renamed.typedFields?.product?.name == "Apple Mac Studio M5 Max 64G 1T 台式机")
        #expect(renamed.sourceTitle == "Apple Mac Studio M5 Max 64G 1T 台式机")

        // A price taken for a name gives way, and is never taken for one.
        let plan = try await product("￥10.80 x 3期", price: 31.9, url: "https://item.jd.com/10235704280310.html")
        try await items.fillProductName("光明优倍牛奶280ml 低温鲜奶组合装", forItem: plan, now: now)
        #expect(try await items.item(id: plan)?.typedFields?.product?.name == "光明优倍牛奶280ml 低温鲜奶组合装")
        try await items.fillProductName("￥10.80 x 3期", forItem: plan, now: now)
        #expect(try await items.item(id: plan)?.typedFields?.product?.name == "光明优倍牛奶280ml 低温鲜奶组合装")

        // Nor is a tab's label (Tmall's reviews).
        let tab = try await product("用户评价·600+", price: 5999, url: "https://detail.tmall.com/item.htm?id=851980583193")
        try await items.fillProductName("Apple/苹果 Mac mini 台式主机 2024款 M4 芯片", forItem: tab, now: now)
        #expect(try await items.item(id: tab)?.typedFields?.product?.name == "Apple/苹果 Mac mini 台式主机 2024款 M4 芯片")

        // The shop's own name isn't a product's.
        let pdd = try await product("mobile.yangkeduo.com", price: 99, url: "https://mobile.yangkeduo.com/goods.html?ps=x")
        try await items.fillProductName("拼多多", forItem: pdd, now: now)
        #expect(try await items.item(id: pdd)?.typedFields?.product?.name == "mobile.yangkeduo.com")
    }

    /// A JD link read without a sign-in landed on JD's home page: its words, and the
    /// title and summary made from them, give way to the product page's, understood again.
    @Test func aStandInPagesWordsGiveWayToTheProductPage() async throws {
        let id = try await product("Mac Studio M5 Max", price: 28239, url: "https://item.jd.com/100312409573.html")
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id) else { return }
            item.contentText = "家用电器 手机 运营商 数码 电脑 办公 家居 家具 家装 厨具 男装 女装 童装 内衣"
            item.aiTitle = "京东(JD.COM)-正品低价、品质保障、配送及时、轻松购物"
            item.summary = "京东是综合网上购物商城。"
            try item.update(db)
        }
        let page = String(repeating: "Apple Mac Studio M5 Max 64G 1T 台式机，M5 Max 芯片。", count: 8)
        #expect(try await items.replaceStandInPage(page, name: "Apple Mac Studio M5 Max", forItem: id, now: now))
        let item = try #require(try await items.item(id: id))
        #expect(item.contentText == page)
        #expect(item.aiTitle == nil)
        #expect(item.summary == nil)
        let jobs = try await database.writer.read { db in try JobRecord.filter(Column("itemID") == id).fetchAll(db) }
        #expect(jobs.map(\.stage) == [.understand])

        // Its own page's words stay, and nothing is understood again.
        #expect(try await items.replaceStandInPage(page, name: "Apple Mac Studio M5 Max", forItem: id, now: now) == false)
        let lamp = try await product("Desk Lamp", price: 40, url: "https://shop.example.com/lamp")
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: lamp) else { return }
            item.contentText = "Desk Lamp with a warm light and a weighted base."
            try item.update(db)
        }
        let lampPage = String(repeating: "Desk Lamp, warm light, weighted base. ", count: 8)
        #expect(try await items.replaceStandInPage(lampPage, name: "Desk Lamp", forItem: lamp, now: now) == false)
    }

    /// A picture from the page as a browser shows it, for an item saved without one; one
    /// it has stays.
    @Test func aPagesPictureFillsOnlyAMissingOne() async throws {
        let id = try await product("Mac Studio M5 Max", price: 28239, url: "https://item.jd.com/100312409573.html")
        try await items.fillImage("https://img14.360buyimg.com/n1/jfs/t1/mac.jpg", forItem: id, now: now)
        let item = try #require(try await items.item(id: id))
        #expect(item.heroImageURL == "https://img14.360buyimg.com/n1/jfs/t1/mac.jpg")
        #expect(item.typedFields?.product?.imageURL == "https://img14.360buyimg.com/n1/jfs/t1/mac.jpg")
        try await items.fillImage("https://img14.360buyimg.com/n1/jfs/t1/other.jpg", forItem: id, now: now)
        #expect(try await items.item(id: id)?.heroImageURL == "https://img14.360buyimg.com/n1/jfs/t1/mac.jpg")
        // Not a web address: nothing.
        let lamp = try await product("Desk Lamp", price: 40, url: "https://shop.example.com/lamp")
        try await items.fillImage("data:image/png;base64,AAAA", forItem: lamp, now: now)
        #expect(try await items.item(id: lamp)?.heroImageURL == nil)
    }

    /// A marketplace's seller ("光明京东自营旗舰店") replaces the marketplace's own name,
    /// and its page's words aren't shown with the product.
    @Test func aMarketplacesSellerIsItsShop() async throws {
        let milk = try await product("光明优倍有机鲜牛奶", price: 36.9, url: "https://item.jd.com/100269213062.html")
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: milk) else { return }
            item.typedFields?.product?.store = "京东(JD.COM)"
            item.summary = "你好，jd_user 已买到的宝贝 同款最低价"
            try item.update(db)
        }
        try await items.fillStore("光明京东自营旗舰店", forItem: milk, now: now)
        let item = try #require(try await items.item(id: milk))
        #expect(item.typedFields?.product?.store == "光明京东自营旗舰店")
        #expect(item.card.byline == "光明京东自营旗舰店")
        #expect(item.card.snippet == nil)
        // A shop the item names already stays.
        try await items.fillStore("另一家店", forItem: milk, now: now)
        #expect(try await items.item(id: milk)?.typedFields?.product?.store == "光明京东自营旗舰店")
    }

    /// JD's "国补领后 ¥28,239" with ¥29,739 beside it: the full price is kept, and shown,
    /// only above the price.
    @Test func aFullPriceIsKeptOnlyAboveThePrice() async throws {
        let id = try await product("Mac Studio M5 Max", price: 28239, url: "https://item.jd.com/100312409573.html")
        try await items.recordFullPrice(29739, forItem: id, now: now)
        let item = try #require(try await items.item(id: id))
        #expect(item.typedFields?.product?.fullPrice == 29739)
        #expect(item.card.fullPrice != nil)
        try await items.recordFullPrice(28000, forItem: id, now: now)
        let cleared = try #require(try await items.item(id: id))
        #expect(cleared.typedFields?.product?.fullPrice == nil)
        #expect(cleared.card.fullPrice == nil)
    }

    @Test func aShopsSignInIsAskedForUntilThePriceIsRead() async throws {
        var item = ItemRecord(
            envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://mobile.yangkeduo.com/goods.html?ps=x")),
            now: now
        )
        item.typedFields = nil
        let record = item
        try await database.writer.write { db in try record.insert(db) }
        try await items.markNeedsSignIn(forItem: item.id, now: now)
        #expect(try #require(try await items.item(id: item.id)).card.needsSignIn)
        try await items.recordPrice(11299, currency: "CNY", origin: .user, forItem: item.id, now: now)
        let read = try #require(try await items.item(id: item.id))
        #expect(read.typedFields?.needsSignIn == nil)
        #expect(!read.card.needsSignIn)
    }

    @Test func aDealIsKeptBesideThePrice() async throws {
        let id = try await product("MacBook Pro", price: 26124, url: "https://item.m.jd.com/product/1.html")
        try await items.recordDeal(ProductFields.Deal(price: 24624, label: "国补后"), forItem: id, now: now)
        let product = try #require(try await items.item(id: id)?.typedFields?.product)
        #expect(product.price == 26124)
        #expect(product.deal?.label == "国补后")
        let card = try #require(try await items.item(id: id)).card
        #expect(card.deal?.hasPrefix("国补后 ") == true)
        try await items.recordDeal(nil, forItem: id, now: now)
        #expect(try await items.item(id: id)?.typedFields?.product?.deal == nil)
    }

    /// Price Watch: Off unless set on the product or a group of it, or the product has
    /// a target price (Daily); its own setting wins over its groups'.
    @Test func watchedProductsAreDueByTheirSetting() async throws {
        let coat = try await product("Wool Coat", price: 120, url: "https://shop.example.com/coat")
        let lamp = try await product("Desk Lamp", price: 40, url: "https://shop.example.com/lamp")
        let chair = try await product("Office Chair", price: 300, url: "https://shop.example.com/chair")
        let sofa = try await product("Sofa", price: 900, url: "https://shop.example.com/sofa")
        let rug = try await product("Rug", price: 200, url: "https://shop.example.com/rug")
        try await items.setPriceWatch(.daily, forItem: lamp, now: now)
        try await items.setTargetPrice(250, forItem: chair, now: now)
        let home = try await groups.createGroup(title: "Home", itemIDs: [sofa, rug], now: now)
        try await groups.setPriceWatch(.weekly, forGroup: home, now: now)
        try await items.setPriceWatch(.off, forItem: rug, now: now)
        // Saved now: a product never checked counts from when it was saved.
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE item SET createdAt = ?", arguments: [now])
        }

        let watched = try await items.watchedProducts()
        #expect(Set(watched.map(\.id)) == [lamp, chair, sofa])
        #expect(watched.first { $0.id == sofa }?.watch == .weekly)
        #expect(!watched.contains { $0.id == coat })
        // Lists mark the same products, live.
        for try await ids in items.watchedProductIDs() {
            #expect(ids == [lamp, chair, sofa])
            break
        }

        #expect(try await items.productIDsDueForPriceCheck(now: now, limit: 10).isEmpty)
        let tomorrow = try await items.productIDsDueForPriceCheck(now: now.addingTimeInterval(86_400), limit: 10)
        #expect(Set(tomorrow) == [lamp, chair])
        let nextWeek = try await items.productIDsDueForPriceCheck(now: now.addingTimeInterval(7 * 86_400), limit: 10)
        #expect(Set(nextWeek) == [lamp, chair, sofa])

        // Checked today, the lamp waits for tomorrow.
        try await items.recordPrice(39, currency: "USD", forItem: lamp, now: now.addingTimeInterval(86_400))
        let later = try await items.productIDsDueForPriceCheck(now: now.addingTimeInterval(86_400 + 3600), limit: 10)
        #expect(later == [chair])
    }

    /// A watched product whose shop showed its sign-in is reminded of, in the day.
    @Test func productsLaterwiseCantReadAreRemindedOf() async throws {
        let bag = try await product("Bag", price: 299, url: "https://detail.tmall.com/item.htm?id=1")
        try await items.setPriceWatch(.daily, forItem: bag, now: now)
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE item SET createdAt = ?", arguments: [now])
        }
        #expect(try await items.priceCheckReminders(now: now).isEmpty)
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: bag) else { return }
            item.typedFields?.needsSignIn = true
            try item.update(db)
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let reminders = try await items.priceCheckReminders(now: now, calendar: calendar)
        #expect(reminders.map(\.product.id) == [bag])
        let at = try #require(reminders.first?.at)
        #expect(at >= now.addingTimeInterval(2 * 3600))
        #expect((9..<21).contains(calendar.component(.hour, from: at)))
    }

    @Test func similarProductsAreSuggestedTogetherThenJoinTheirGroup() async throws {
        let first = try await product("Women's Wool Blend Long Coat Camel", price: 120, url: "https://a.example.com/1")
        _ = try await product("Ceramic Desk Lamp", price: 40, url: "https://b.example.com/2")
        #expect(try await groups.groupSimilarProducts(itemID: first, autoAccept: false, now: now) == nil)

        let second = try await product("Long Wool Coat for Women, Camel", price: 95, url: "https://c.example.com/3")
        let suggested = try #require(try await groups.groupSimilarProducts(itemID: second, autoAccept: false, now: now))
        #expect(try await groups.group(id: suggested)?.state == .suggested)

        // Saved again: no second group.
        #expect(try await groups.groupSimilarProducts(itemID: second, autoAccept: false, now: now) == nil)

        let third = try await product("Camel Wool Coat (Women)", price: 150, url: "https://d.example.com/4")
        let joined = try await groups.groupSimilarProducts(itemID: third, autoAccept: true, now: now)
        #expect(joined == suggested)
    }

    @Test func proGetsAComparisonGroupStraightAway() async throws {
        let first = try await product("MacBook Air 13-inch M4 16GB", price: 1099, url: "https://a.example.com/1")
        _ = first
        let second = try await product("Apple MacBook Air 13 M4 16GB 512GB", price: 1199, url: "https://b.example.com/2")
        let id = try #require(try await groups.groupSimilarProducts(itemID: second, autoAccept: true, now: now))
        #expect(try await groups.group(id: id)?.state == .accepted)
    }

    @Test func namesMatchByTheirWordsOrCharacters() {
        #expect(ProductMatching.similarity("Wool Coat Camel", "Camel wool coat") == 1)
        #expect(ProductMatching.similarity("Wool Coat", "Desk Lamp") == 0)
        #expect(ProductMatching.similarity("女士羊毛大衣 驼色", "驼色羊毛大衣") >= ProductMatching.threshold)
    }

    /// A product saved from its own link, unless given one.
    func record(_ name: String, price: Double? = nil, brand: String? = nil, url: String? = nil) -> ItemRecord {
        let link = url ?? "https://shop.example.com/products/\(UUID().uuidString)"
        var item = ItemRecord(
            envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: link), title: name), now: now
        )
        item.typedFields = TypedFields(product: ProductFields(name: name, brand: brand, price: price, currency: "USD"))
        return item
    }

    @Test func theSameProductMatchesAndOthersDont() {
        // Model numbers decide.
        #expect(ProductMatching.matches(record("Sony WH-1000XM5 Wireless Headphones"), record("WH-1000XM5 Noise Cancelling Headphones, Black")))
        #expect(!ProductMatching.matches(record("Sony WH-1000XM5 Wireless Headphones"), record("Sony WH-1000XM4 Wireless Headphones")))
        // Sizes aren't model numbers.
        #expect(ProductMatching.matches(record("MacBook Air 13-inch M4 16GB"), record("Apple MacBook Air 13 M4 16GB 512GB")))
        // Prices far apart.
        #expect(!ProductMatching.matches(record("Long Wool Coat Camel", price: 30), record("Camel Long Wool Coat", price: 400)))
        // Other brands.
        #expect(!ProductMatching.matches(
            record("Running Shoes Pegasus 41", brand: "Nike"), record("Running Shoes Ultraboost", brand: "Adidas")
        ))
        // One word in common isn't enough; shop words don't count.
        #expect(!ProductMatching.matches(record("Amazon Essentials Wool Sweater"), record("SHEIN Wool Socks")))
        // Another storage or screen size is another product to compare; memory isn't storage.
        #expect(!ProductMatching.matches(record("Apple iPhone 18 Pro 256GB バーガンディ"), record("Apple iPhone 18 Pro 512GB バーガンディ")))
        #expect(!ProductMatching.matches(record("MacBook Air 13-inch M4"), record("MacBook Air 15-inch M4")))
        #expect(ProductMatching.matches(record("iPhone 18 Pro 256GB Black"), record("Apple iPhone 18 Pro (256 GB) - Silver")))
        #expect(ProductMatching.variantsDiffer("iPhone 18 Pro ２５６ＧＢ", "iPhone 18 Pro 1TB"))
        #expect(ProductMatching.variantsDiffer("Case Black", "Case White"))
        #expect(!ProductMatching.variantsDiffer("Case Black", "Case Black, redesigned"))
        #expect(!ProductMatching.variantsDiffer("MacBook Air M4 16GB", "MacBook Air M4 24GB"))
        // The same link, whatever the names.
        #expect(ProductMatching.matches(
            record("Coat", url: "https://www.amazon.com/dp/B0ABC12345?tag=x"), record("Something else", url: "https://amazon.com/x/dp/B0ABC12345")
        ))
    }

    @Test func productLinksMatchWhateverTheirTracking() {
        let amazon = ProductURL.key(URL(string: "https://www.amazon.com/Wool-Coat/dp/B0ABC12345/ref=sr_1_3?tag=x"))
        #expect(amazon == ProductURL.key(URL(string: "https://amazon.com/dp/B0ABC12345?psc=1")))
        #expect(amazon != ProductURL.key(URL(string: "https://amazon.co.jp/dp/B0ABC12345")))
        // Pinduoduo's shared links are all goods1.html, told apart by their share code.
        let pinduoduo = ProductURL.key(URL(string: "https://mobile.yangkeduo.com/goods1.html?ps=ajMbTrKP3s"))
        #expect(pinduoduo != ProductURL.key(URL(string: "https://mobile.yangkeduo.com/goods1.html?ps=QRtDwtBmwT")))
        // ZOZOTOWN's colour and size is its `did`; elsewhere `did` is a device's, not a product's.
        #expect(ProductURL.key(URL(string: "https://zozo.jp/shop/x/goods/123/?did=456")) == "zozo.jp/shop/x/goods/123?did=456")
        #expect(ProductURL.key(URL(string: "https://news.example.com/story?did=abc")) == "news.example.com/story")
        #expect(pinduoduo == ProductURL.key(URL(string: "https://mobile.yangkeduo.com/goods1.html?ps=ajMbTrKP3s&_x_src=share")))
        #expect(PageText.isLogoImage("https://img.example.com/static/logo-2x.png"))
        #expect(!PageText.isLogoImage("https://img.example.com/goods/12345.jpg"))
        // Amazon's Prime badge is its own picture, not the product's.
        #expect(PageText.isLogoImage("https://m.media-amazon.com/images/G/09/prime/primelogo._CB485939374_.png"))
        #expect(!PageText.isLogoImage("https://m.media-amazon.com/images/I/71x2e9oZVXL._AC_SL1500_.jpg"))
        let temu = ProductURL.key(URL(string: "https://www.temu.com/goods.html?goods_id=601&_x_sessn_id=abc&refer_page_name=home"))
        #expect(temu == "temu.com/goods.html?goods_id=601")
        // Each variant of a product is its own: Target's child item, eBay's variation.
        #expect(ProductURL.key(URL(string: "https://www.target.com/p/quencher/-/A-87654321?preselect=89012345&lnk=snav"))
            == "target.com/p/quencher/-/A-87654321?preselect=89012345")
        #expect(ProductURL.key(URL(string: "https://www.ebay.com/itm/314159265358?var=1&mkevt=1"))
            != ProductURL.key(URL(string: "https://www.ebay.com/itm/314159265358?var=2&mkevt=1")))
        #expect(ProductURL.key(URL(string: "https://shop.example.com/products/coat/?utm_source=ig"))
            == ProductURL.key(URL(string: "https://shop.example.com/products/coat")))
    }

    @Test func aTargetIsAnnouncedOnceWhenReached() {
        #expect(PriceAlert.notice(for: .dropped(from: 320, to: 289, currency: "CNY"), target: 299, includesDrops: false)
            == .reachedTarget(price: 289, target: 299))
        // Already under it: said before.
        #expect(PriceAlert.notice(for: .dropped(from: 289, to: 279, currency: "CNY"), target: 299, includesDrops: false) == nil)
        #expect(PriceAlert.notice(for: .unchanged(289), target: 299, includesDrops: true) == nil)
        // Drops are told to Pro.
        #expect(PriceAlert.notice(for: .dropped(from: 400, to: 350, currency: "CNY"), target: 299, includesDrops: true)
            == .dropped(from: 400, to: 350))
        #expect(PriceAlert.notice(for: .dropped(from: 400, to: 350, currency: "CNY"), target: nil, includesDrops: false) == nil)
    }

    @Test func aTargetPriceIsKeptAndCleared() async throws {
        let id = try await product("Wool Coat", price: 120, url: "https://shop.example.com/coat")
        try await items.setTargetPrice(99, forItem: id)
        #expect(try await items.item(id: id)?.targetPrice == 99)
        try await items.setTargetPrice(0, forItem: id)
        #expect(try await items.item(id: id)?.targetPrice == nil)
    }

    /// A price tag photographed in a shop, as Scan Price Tag saves it.
    func tag(_ name: String, price: Double, store: String, barcode: String? = nil) async throws -> ItemRecord {
        let fields = TypedFields(product: ProductFields(name: name, price: price, currency: "USD", store: store, origin: .user, barcode: barcode))
        let item = ItemRecord(
            envelope: CaptureEnvelope(
                id: ULID(), device: "d", surface: .inApp, payloadFiles: [PayloadFile(fileName: "0-tag.jpg", contentType: "public.jpeg")],
                userTitle: name, userFields: fields
            ),
            now: now
        )
        try await database.writer.write { db in try item.insert(db) }
        return item
    }

    @Test func aTagScannedAgainInTheSameShopIsTheSameItem() async throws {
        let beans = try await tag("Colombian Coffee Beans 500g", price: 12.99, store: "Trader Joe's", barcode: "036000291452")
        #expect(beans.kind == .image)
        #expect(beans.typedFields?.product?.origin == .user)
        // The same barcode in the same shop, whatever the name read this time.
        #expect(try await items.shelfProduct(barcode: "036000291452", name: "Coffee", store: "trader joe's")?.id == beans.id)
        // Another barcode isn't it; nor is another shop.
        #expect(try await items.shelfProduct(barcode: "5012345678900", name: "Colombian Coffee Beans 500g", store: "Trader Joe's") == nil)
        #expect(try await items.shelfProduct(barcode: "036000291452", name: "Colombian Coffee Beans 500g", store: "Safeway") == nil)
        // Without a barcode, the same name.
        let milk = try await tag("Organic Whole Milk", price: 5.49, store: "Safeway")
        #expect(try await items.shelfProduct(barcode: nil, name: "Organic Whole Milk", store: "Safeway")?.id == milk.id)
        #expect(try await items.shelfShops().sorted() == ["Safeway", "Trader Joe's"])
    }

    @Test func theSameBarcodeIsTheSameProductInAnyShop() async throws {
        let here = try await tag("Coffee Beans", price: 12.99, store: "Trader Joe's", barcode: "036000291452")
        let there = try await tag("Colombian Whole Bean Coffee", price: 14.50, store: "Safeway", barcode: "036000291452")
        let other = try await tag("Coffee Beans", price: 12.49, store: "Safeway", barcode: "5012345678900")
        #expect(ProductMatching.matches(here, there))
        #expect(!ProductMatching.matches(here, other))
    }
}
