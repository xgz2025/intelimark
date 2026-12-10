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

struct PageHeadlineTests {
    static let seoTitle = "2011 Mac mini Home Cloud & Offline AI Server (₹770/Yr) | Medium"
    static let headline = "I Turned a 15-Year-Old Mac mini Into an 11W Private Cloud & Offline AI Brain (And Fired iCloud)"

    /// Medium titles a story for search engines; its readers know it by its headline.
    @Test func aStoryIsTitledByTheHeadlineItShows() {
        #expect(PageHeadline.title(pageTitle: Self.seoTitle, headline: Self.headline, siteName: "Medium") == Self.headline)
        #expect(PageHeadline.title(pageTitle: Self.seoTitle, meta: [PageHeadline.metaKey: Self.headline]) == Self.headline)
    }

    @Test func aTitleHoldingItsHeadlineStaysAsItIs() {
        let title = "Moving a CI job off GitHub's runners | DEV Community"
        #expect(PageHeadline.title(pageTitle: title, headline: "Moving a CI job off GitHub's runners") == title)
        #expect(PageHeadline.title(pageTitle: "Hello", headline: "Hello") == "Hello")
    }

    /// A heading that is the site's name, a section's, or another story's is no headline.
    @Test func aHeadingThatIsNoHeadlineIsLeft() {
        #expect(PageHeadline.title(pageTitle: "Why tides turn | The Ocean Log", headline: "The Ocean Log") == "Why tides turn | The Ocean Log")
        #expect(PageHeadline.title(pageTitle: "Why tides turn", headline: "Ocean Log", siteName: "Ocean Log") == "Why tides turn")
        #expect(PageHeadline.title(pageTitle: "Why tides turn twice a day", headline: "Latest Science News") == "Why tides turn twice a day")
        #expect(PageHeadline.title(pageTitle: "Why tides turn", headline: "Hi") == "Why tides turn")
        #expect(PageHeadline.title(pageTitle: "Why tides turn", headline: String(repeating: "tides turn ", count: 40)) == "Why tides turn")
    }

    @Test func aPageWithoutATitleIsTitledByItsHeadline() {
        #expect(PageHeadline.title(pageTitle: nil, headline: "  Why tides\nturn  ") == "Why tides turn")
        #expect(PageHeadline.title(pageTitle: "  ", headline: nil) == nil)
    }

    /// A shop's title stays as the shop gives it: its product's name comes from its data.
    @Test func aProductsTitleIsLeft() {
        let title = "Amazon.com: Sony WH-1000XM6 Wireless Headphones"
        let meta = [PageHeadline.metaKey: "Sony WH-1000XM6 Wireless Noise Canceling Headphones", "og:price:amount": "348"]
        #expect(PageHeadline.title(pageTitle: title, meta: meta) == title)
        #expect(PageHeadline.title(pageTitle: title, meta: [PageHeadline.metaKey: meta[PageHeadline.metaKey]!, "og:type": "product"]) == title)
        #expect(PageHeadline.title(pageTitle: title, meta: nil) == title)
    }

    @Test func chineseAndJapaneseHeadlinesAreMatchedByTheirCharacters() {
        #expect(PageHeadline.title(pageTitle: "旧电脑改造私有云 | 某站", headline: "我把十五年的旧电脑改造成私有云") == "我把十五年的旧电脑改造成私有云")
    }
}
