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

/// The text shopping and content apps share or copy, from the apps people save from most.
struct SharedTextTests {
    @Test func shopsNameTheirProductInCornerBrackets() {
        let taobao = "【淘宝】假一赔四 https://e.tb.cn/h.j146NQmaKjp4in7?tk=hivCTugojyy CA381 「【教育优惠】Apple/苹果 MacBook Air"
        #expect(SharedText.firstLink(in: taobao)?.host() == "e.tb.cn")
        #expect(SharedText.title(in: taobao) == "【教育优惠】Apple/苹果 MacBook Air")
        #expect(SharedText.app(in: taobao) == "淘宝")
        let jd = "【京东】https://3.cn/37LSEk-6?jkl=@R68mA3wP0K@ MF8335 「普利司通防爆轮胎 225/45R17」"
        #expect(SharedText.title(in: jd) == "普利司通防爆轮胎 225/45R17")
        #expect(SharedText.app(in: jd) == "京东")
    }

    @Test func contentAppsLeaveTheirOwnWordsOut() {
        let xiaohongshu = "秋天最好看的咖啡馆 http://xhslink.com/a/AbC123，复制本条信息，打开【小红书】App查看精彩内容！"
        #expect(SharedText.title(in: xiaohongshu) == "秋天最好看的咖啡馆")
        #expect(SharedText.firstLink(in: xiaohongshu)?.absoluteString == "http://xhslink.com/a/AbC123")
        let douyin = "7.43 复制打开抖音，看看【小明的作品】超好吃的面馆 #美食 https://v.douyin.com/iAbCdEf/ T@Y.zG 07/01 ycN:/"
        #expect(SharedText.title(in: douyin) == "超好吃的面馆")
        #expect(SharedText.firstLink(in: douyin)?.absoluteString == "https://v.douyin.com/iAbCdEf/")
        let bilibili = "【在家做一杯好咖啡-哔哩哔哩】 https://b23.tv/AbCdEf"
        #expect(SharedText.title(in: bilibili) == "在家做一杯好咖啡")
    }

    @Test func anOrdinarySentenceLeavesTheTitleToThePage() {
        #expect(SharedText.title(in: "Check out this deal on Amazon: https://a.co/d/abc123") == nil)
        #expect(SharedText.firstLink(in: "Check out this deal on Amazon: https://a.co/d/abc123.")?.absoluteString == "https://a.co/d/abc123")
    }
}

struct ProductNameTests {
    @Test func shopsLeaveTheirNamesOut() {
        #expect(ProductName.cleaned("Amazon.com: HydroJug Ease2o 32oz Insulated Water Bottle : Home & Kitchen")
            == "HydroJug Ease2o 32oz Insulated Water Bottle")
        #expect(ProductName.cleaned("Wool Coat - Walmart.com") == "Wool Coat")
        // The shop's name before the product's (Amazon's app shares it so).
        #expect(ProductName.cleaned("Amazon.com | Stanley Quencher H2.0 Tumbler 40 oz") == "Stanley Quencher H2.0 Tumbler 40 oz")
        // A brand that has the shop's name keeps it.
        #expect(ProductName.cleaned("Amazon Basics - USB-C Cable") == "Amazon Basics - USB-C Cable")
        #expect(ProductName.cleaned("HydroJug ease2o 32 oz | eBay") == "HydroJug ease2o 32 oz")
        #expect(ProductName.cleaned("Hydrojug Sport 32oz Black : Target") == "Hydrojug Sport 32oz Black")
        #expect(ProductName.cleaned("普利司通防爆轮胎【行情 报价 价格 评测】-京东") == "普利司通防爆轮胎")
        #expect(ProductName.cleaned("Ease2o (32oz) – Midnight Bats", host: "thehydrojug.com") == "Ease2o (32oz) – Midnight Bats")
        #expect(ProductName.cleaned("Ease2o (32oz) – Black | HydroJug", host: "thehydrojug.com") == "Ease2o (32oz) – Black")
    }

    /// Tmall's title: a promotion in brackets before the name, selling words after it.
    @Test func chineseShopsLeaveTheirPromotionsOut() {
        #expect(ProductName.cleaned("【国补叠加教育优惠/以旧换新】 Apple/苹果 Mac mini 台式主机 2024款 M4 芯片 设计办公 优惠直降 官方正品-tmall.com天猫")
            == "Apple/苹果 Mac mini 台式主机 2024款 M4 芯片")
        // A name that ends in what it is stays whole.
        #expect(ProductName.cleaned("罗莱家纺 羽绒冬被 A类阻螨 90鹅绒被子") == "罗莱家纺 羽绒冬被 A类阻螨 90鹅绒被子")
        #expect(ProductName.cleaned("【好评】") == "【好评】")
    }
}
