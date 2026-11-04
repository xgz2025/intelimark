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
@testable import Capture

struct RecentPageTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "RecentPage-\(UUID().uuidString)")
    let product = URL(string: "https://item.taobao.com/item.htm?id=812345678901")!
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var page: RecentPage {
        RecentPage(
            url: product, title: "Apple/苹果 AirPods Pro 2 主动降噪 无线蓝牙耳机-淘宝网",
            summary: "欢迎前来淘宝网实力旺铺，选购Apple/苹果 AirPods Pro 2 主动降噪 无线蓝牙耳机", shownAt: now
        )
    }

    /// Safari on iPad shares a big shop's page as its words alone: the page just shown.
    @Test func wordsNamingThePageJustShownAreThatPage() throws {
        let file = folder.appending(path: "recent-page.json")
        try page.write(to: file)
        var content = SharedContent(text: "Apple/苹果 AirPods Pro 2 主动降噪 无线蓝牙耳机-淘宝网")
        content.usePage(RecentPage.take(from: file, now: now.addingTimeInterval(120)))
        #expect(content.url == product)
        #expect(content.text == nil)
        #expect(content.title == page.title)
        #expect(content.sourceApp == "com.apple.Safari")
        // Kept: the same page may be shared again; not once it's old.
        #expect(RecentPage.take(from: file, now: now.addingTimeInterval(600)) != nil)
        #expect(RecentPage.take(from: file, now: now.addingTimeInterval(2 * 3600)) == nil)
    }

    @Test func itsDescriptionOrTitleWithOtherSpacesNamesIt() {
        var described = SharedContent(text: "欢迎前来淘宝网实力旺铺，选购Apple/苹果 AirPods Pro 2\n主动降噪 无线蓝牙耳机")
        described.usePage(page)
        #expect(described.url == product)

        var titled = SharedContent(title: "Apple/苹果 AirPods Pro 2 主动降噪 无线蓝牙耳机")
        titled.usePage(page)
        #expect(titled.url == product)
    }

    /// Taobao's phone page is titled "商品详情" alone, and Safari shares it as that title:
    /// the page just shown, named by its product, but not a while later.
    @Test func aShopsBareTitleSharedAMomentLaterIsThatPage() {
        let taobao = URL(string: "https://pages-g.m.taobao.com/wow/z/app/detail-next/item/index?id=1081555706947")!
        let shown = Date()
        let page = RecentPage(url: taobao, title: "商品详情", summary: nil, name: "Apple/苹果 iPhone 17 Pro Max 256GB", shownAt: shown)

        var shared = SharedContent(title: "商品详情")
        shared.usePage(page, now: shown.addingTimeInterval(30))
        #expect(shared.url == taobao)
        #expect(shared.title == "Apple/苹果 iPhone 17 Pro Max 256GB")

        var later = SharedContent(title: "商品详情")
        later.usePage(page, now: shown.addingTimeInterval(20 * 60))
        #expect(later.url == nil)
    }

    /// Other words, nothing at all (a PDF Safari shares as nothing), or a link already
    /// shared: not the page.
    @Test func otherWordsOrNothingAreNotThePage() {
        var other = SharedContent(text: "Pick up milk on the way home")
        other.usePage(page)
        #expect(other.url == nil)
        #expect(other.text == "Pick up milk on the way home")

        var nothing = SharedContent()
        nothing.usePage(page)
        #expect(nothing.url == nil)

        let shared = URL(string: "https://item.jd.com/100012043978.html")!
        var linked = SharedContent(url: shared, title: page.title)
        linked.usePage(page)
        #expect(linked.url == shared)

        // A few of its words don't tell it's that page.
        var few = SharedContent(text: "AirPods Pro")
        few.usePage(page)
        #expect(few.url == nil)
    }
}
