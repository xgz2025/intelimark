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

struct ShowTextTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }()
    let reference = Date(timeIntervalSince1970: 1_794_000_000)   // November 2026

    func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
    }

    @Test func readsAConcertETicket() throws {
        let text = """
            Mobile Entry Ticket
            Event: The Lumineers — Automatic World Tour
            Venue: Madison Square Garden
            Saturday, 2026-12-12
            Doors 18:30  Show starts 20:00
            Section 112 Row F Seat 7
            Order # 41-22775/NY1
            """
        let ticket = try #require(ShowText.parse(text, reference: reference, calendar: calendar))
        #expect(ticket.name == "The Lumineers — Automatic World Tour")
        #expect(ticket.venue == "Madison Square Garden")
        #expect(ticket.startDate == date(2026, 12, 12, 20, 0))
        #expect(ticket.doorsAt == date(2026, 12, 12, 18, 30))
        #expect(ticket.seat == "Section 112 · Row F · Seat 7")
    }

    @Test func readsAChineseShowTicket() throws {
        let text = """
            电子票
            演出名称：周杰伦 嘉年华世界巡回演唱会
            演出时间：2026年12月20日 19:30 开演
            演出场馆：上海体育场
            看台 3排12座
            """
        let ticket = try #require(ShowText.parse(text, reference: reference, calendar: calendar))
        #expect(ticket.name == "周杰伦 嘉年华世界巡回演唱会")
        #expect(ticket.venue == "上海体育场")
        #expect(ticket.startDate == date(2026, 12, 20, 19, 30))
        #expect(ticket.seat == "3排12座")
    }

    @Test func readsAJapaneseTicket() throws {
        let text = """
            電子チケット
            公演名：劇団四季 ライオンキング
            12月5日(土) 開場 12:15 開演 13:00
            会場：四季劇場［春］
            1階 S席 12列 8番
            """
        let ticket = try #require(ShowText.parse(text, reference: reference, calendar: calendar))
        #expect(ticket.name == "劇団四季 ライオンキング")
        #expect(ticket.venue == "四季劇場［春］")
        #expect(ticket.startDate == date(2026, 12, 5, 13, 0))
        #expect(ticket.doorsAt == date(2026, 12, 5, 12, 15))
        #expect(ticket.seat == "12列8番")
    }

    @Test func aTicketWithoutAShowsDetailsIsNotOne() {
        #expect(ShowText.parse("Support ticket #4821 opened 2026-10-20", reference: reference, calendar: calendar) == nil)
        #expect(ShowText.parse("Joe's Diner\nTicket #45 Table 6\nLocation: Main St\n2026-10-20 19:05\nTotal $42.10", reference: reference, calendar: calendar) == nil)
        #expect(ShowText.parse("Meeting at 14:05 on 2026-10-20 in room B12", reference: reference, calendar: calendar) == nil)
    }
}

struct JapanShopTests {
    @Test func yenOrYuanByTheShop() {
        let amazon = URL(string: "https://www.amazon.co.jp/dp/B0FRZ2ZKXQ")
        #expect(ShopLink.currency("CNY", at: amazon) == "JPY")
        #expect(ShopLink.currency(nil, at: amazon) == "JPY")
        #expect(ShopLink.currency("CNY", at: URL(string: "https://jp.mercari.com/item/m123")) == "JPY")
        #expect(ShopLink.currency("CNY", at: URL(string: "https://www.yodobashi.com/product/100000001/")) == "JPY")
        #expect(ShopLink.currency("CNY", at: URL(string: "https://lohaco.yahoo.co.jp/store/h-lohaco/item/x/")) == "JPY")
        // Amazon's Japanese app shares its short link: "￥" there is yen; its dollars stay.
        let short = URL(string: "https://amzn.asia/d/0abcDEF")
        #expect(ShopLink.currency("CNY", at: short) == "JPY")
        #expect(ShopLink.currency("SGD", at: short) == "SGD")
        #expect(ShopLink.currency(nil, at: short) == nil)
        #expect(ShopLink.currency("CNY", at: URL(string: "https://www.apple.com/jp/shop/buy-iphone")) == "JPY")
        #expect(ShopLink.currency("JPY", at: URL(string: "https://item.jd.com/100.html")) == "CNY")
        #expect(ShopLink.currency("JPY", at: URL(string: "https://www.apple.com.cn/shop/buy-iphone")) == "CNY")
        // Any other currency, or a shop of neither country, keeps what was read.
        #expect(ShopLink.currency("USD", at: amazon) == "USD")
        #expect(ShopLink.currency("CNY", at: URL(string: "https://www.amazon.com/dp/B0")) == "CNY")
        #expect(ShopLink.currency(nil, at: URL(string: "https://www.amazon.com/dp/B0")) == nil)
    }

    @Test func japaneseShopsAreShops() {
        for link in ["https://item.rakuten.co.jp/shop/item/", "https://store.shopping.yahoo.co.jp/shop/item.html",
                     "https://lohaco.yahoo.co.jp/store/h-lohaco/item/abc/", "https://jp.mercari.com/item/m123",
                     "https://zozo.jp/shop/brand/goods/1/", "https://www.yodobashi.com/product/100000001/",
                     "https://www.biccamera.com/bc/item/1/", "https://www.qoo10.jp/item/1"] {
            #expect(ProductPage.isShop(URL(string: link)), "\(link)")
        }
        #expect(!ProductPage.isShop(URL(string: "https://news.yahoo.co.jp/articles/1")))
    }

    @Test func japaneseShopsTitlesAreTheProductsNames() {
        #expect(ProductName.cleaned("【楽天市場】アイリスオーヤマ 電気ケトル 1.0L：アイリスプラザ 楽天市場店") == "アイリスオーヤマ 電気ケトル 1.0L")
        #expect(ProductName.cleaned("ニンテンドースイッチ2 本体 by メルカリ") == "ニンテンドースイッチ2 本体")
        #expect(ProductName.cleaned("ヨドバシ.com - ソニー WH-1000XM6【無料配達】") == "ソニー WH-1000XM6")
        #expect(ProductName.cleaned("サントリー 天然水 2L×6本 - 通販 - Yahoo!ショッピング") == "サントリー 天然水 2L×6本")
        #expect(ProductName.cleaned("Amazon.co.jp: Apple AirPods Pro 3 : 家電＆カメラ") == "Apple AirPods Pro 3")
    }
}
