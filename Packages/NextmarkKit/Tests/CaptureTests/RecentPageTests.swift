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

    /// Safari shares a busy page without its page script's results: what the extension
    /// noted the page showing (its headline, a product's price) still comes with it.
    @Test func aPageSharedWithoutItsScriptKeepsWhatItShowed() throws {
        let file = folder.appending(path: "recent-page.json")
        let shown = URL(string: "https://shop.example.com/products/mask?variant=42")!
        try RecentPage(
            url: shown, title: "Water Sleeping Mask", summary: nil,
            details: ["laterwise:price": " 34.00 ", "laterwise:currency": "USD", "laterwise:priceSource": "shown",
                      "laterwise:variant": "Original · 70 ml", "html": "<p>never kept</p>"],
            shownAt: now
        ).write(to: file)
        let noted = RecentPage.take(from: file, now: now.addingTimeInterval(30))
        #expect(noted?.details?["html"] == nil)
        #expect(noted?.details?["laterwise:price"] == "34.00")

        var content = SharedContent(url: shown, title: "Water Sleeping Mask")
        content.safariGaveNoLink = true
        content.useShownDetails(noted)
        #expect(content.page?.meta?["laterwise:price"] == "34.00")
        #expect(content.page?.meta?["laterwise:variant"] == "Original · 70 ml")

        // Another variant (its own address), or a page whose script did run: not these.
        var other = SharedContent(url: URL(string: "https://shop.example.com/products/mask?variant=43")!)
        other.safariGaveNoLink = true
        other.useShownDetails(noted)
        #expect(other.page == nil)
        var scripted = SharedContent(url: shown)
        scripted.useShownDetails(noted)
        #expect(scripted.page == nil)
    }

    /// An article titled for search engines: its headline, as the extension noted it.
    @Test func anArticleSharedWithoutItsScriptGetsItsHeadline() {
        let story = URL(string: "https://srinivasa-yadav.medium.com/2011-mac-mini-93bbc6382a3b")!
        let noted = RecentPage(
            url: story, title: "2011 Mac mini Home Cloud & Offline AI Server (₹770/Yr) | Medium", summary: nil,
            details: ["laterwise:headline": "I Turned a 15-Year-Old Mac mini Into an 11W Private Cloud & Offline AI Brain (And Fired iCloud)"],
            shownAt: now
        )
        var content = SharedContent(url: story, title: noted.title)
        content.safariGaveNoLink = true
        content.useShownDetails(noted)
        #expect(content.page?.meta?["laterwise:headline"] != nil)
        #expect(content.title == PageHeadline.title(pageTitle: noted.title, meta: noted.details))
    }

    /// A note written before details were noted still reads.
    @Test func aNoteWithoutDetailsStillReads() throws {
        let file = folder.appending(path: "recent-page.json")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let json = #"{"url":"https://dev.to/a/x","title":"X","shownAt":1800000000}"#
        try Data(json.utf8).write(to: file)
        let noted = RecentPage.take(from: file, now: now.addingTimeInterval(10))
        #expect(noted?.url.absoluteString == "https://dev.to/a/x")
        #expect(noted?.details == nil)
    }
}
