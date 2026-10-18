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
