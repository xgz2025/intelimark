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
import UniformTypeIdentifiers
import Model
@testable import Capture

struct SharedContentTests {
    @Test func linkTextBecomesTheURL() {
        var content = SharedContent(text: "  https://example.com/ramen \n")
        content.promoteLinkText()
        #expect(content.url == URL(string: "https://example.com/ramen"))
        #expect(content.text == nil)
    }

    @Test(arguments: ["ftp://example.com/file", "https://", "just words"])
    func otherTextStaysText(text: String) {
        var content = SharedContent(text: text)
        content.promoteLinkText()
        #expect(content.url == nil)
        #expect(content.text == text)
    }

    @Test func aLinkInAShortTextIsTheLink() {
        var content = SharedContent(text: "Best ramen: https://example.com/ramen.")
        content.promoteLinkText()
        #expect(content.url == URL(string: "https://example.com/ramen"))
        #expect(content.text == "Best ramen: https://example.com/ramen.")
        // An ordinary sentence: the page's own title is better.
        #expect(content.title == nil)
    }

    @Test func shoppingAppSharesAreTheirLinkAndName() {
        var taobao = SharedContent(text: "【淘宝】假一赔四 https://e.tb.cn/h.j146NQmaKjp4in7?tk=hivCTugojyy CA381 「【教育优惠】Apple/苹果 MacBook Air")
        taobao.promoteLinkText()
        #expect(taobao.url == URL(string: "https://e.tb.cn/h.j146NQmaKjp4in7?tk=hivCTugojyy"))
        #expect(taobao.title == "【教育优惠】Apple/苹果 MacBook Air")
        #expect(taobao.sourceApp == "淘宝")

        var jd = SharedContent(text: "【京东】https://3.cn/37LSEk-6?jkl=@R68mA3wP0K@ MF8335 「普利司通防爆轮胎 225/45R17」")
        jd.promoteLinkText()
        #expect(jd.url == URL(string: "https://3.cn/37LSEk-6?jkl=@R68mA3wP0K@"))
        #expect(jd.title == "普利司通防爆轮胎 225/45R17")

        var xiaohongshu = SharedContent(text: "秋天最好看的咖啡馆 http://xhslink.com/a/AbC123，复制本条信息，打开【小红书】App查看精彩内容！")
        xiaohongshu.promoteLinkText()
        #expect(xiaohongshu.url == URL(string: "http://xhslink.com/a/AbC123"))
        #expect(xiaohongshu.title == "秋天最好看的咖啡馆")

        var pinduoduo = SharedContent(text: "https://mobile.yangkeduo.com/goods1.html?ps=gVee5uRS1v")
        pinduoduo.promoteLinkText()
        #expect(pinduoduo.url?.host() == "mobile.yangkeduo.com")
        #expect(pinduoduo.text == nil)
    }

    @Test func aLongNoteMentioningALinkStaysANote() {
        let note = String(repeating: "Notes from the meeting. ", count: 40) + "https://example.com"
        var content = SharedContent(text: note)
        content.promoteLinkText()
        #expect(content.url == nil)
    }

    @Test func aKnownURLIsKept() {
        var content = SharedContent(url: URL(string: "https://a.example"), text: "https://b.example")
        content.promoteLinkText()
        #expect(content.url == URL(string: "https://a.example"))
        #expect(content.text == "https://b.example")
    }

    /// Amazon's phone page shared from Safari is titled "Amazon.com": the product's name,
    /// as the page shows it, is the title; a page's own title stays.
    @Test func aShopPageTitledWithTheShopsNameIsTitledByItsProduct() {
        let name = "Apple AirPods Pro 2 Wireless Earbuds, Active Noise Cancellation"
        var amazon = SharedContent()
        amazon.apply(PageCapture(dictionary: [
            "url": "https://www.amazon.com/dp/B0D1XD1ZV3", "title": "Amazon.com", "meta": ["laterwise:name": name],
        ]))
        #expect(amazon.title == name)
        #expect(amazon.page?.meta?["laterwise:name"] == name)

        var titled = SharedContent()
        titled.apply(PageCapture(dictionary: [
            "url": "https://www.amazon.com/dp/B0D1XD1ZV3", "title": "Amazon.com: Apple AirPods Pro 2", "meta": ["laterwise:name": name],
        ]))
        #expect(titled.title == "Amazon.com: Apple AirPods Pro 2")

        // Taobao's phone page: "商品详情".
        var taobao = SharedContent()
        taobao.apply(PageCapture(dictionary: [
            "url": "https://pages-g.m.taobao.com/wow/z/app/detail-next/item/index?id=1081555706947", "title": "商品详情",
            "meta": ["laterwise:name": "Apple/苹果 iPhone 17 Pro Max 256GB"],
        ]))
        #expect(taobao.title == "Apple/苹果 iPhone 17 Pro Max 256GB")
    }

    /// Medium's page title is for search engines: the share sheet shows the headline.
    @Test func aStoryIsSharedByItsHeadline() {
        let headline = "I Turned a 15-Year-Old Mac mini Into an 11W Private Cloud & Offline AI Brain (And Fired iCloud)"
        var content = SharedContent()
        content.apply(PageCapture(dictionary: [
            "url": "https://srinivasa-yadav.medium.com/2011-mac-mini-private-cloud-offline-ai-brain-93bbc6382a3b",
            "title": "2011 Mac mini Home Cloud & Offline AI Server (₹770/Yr) | Medium",
            "meta": ["laterwise:headline": headline, "og:site_name": "Medium"],
        ]))
        #expect(content.title == headline)
    }

    @Test func textSelectedOnAPageBecomesAQuote() {
        var content = SharedContent(url: URL(string: "https://example.com"), text: "open until midnight")
        content.quoteTextFromPage()
        #expect(content.selection == TextQuote(exact: "open until midnight"))
        #expect(content.text == nil)

        var withoutPage = SharedContent(text: "a thought")
        withoutPage.quoteTextFromPage()
        #expect(withoutPage.selection == nil)
        #expect(withoutPage.text == "a thought")
    }
}

struct PayloadTests {
    let root = FileManager.default.temporaryDirectory.appending(path: "PayloadTests-\(UUID().uuidString)")
    var store: EnvelopeStore { EnvelopeStore(inboxURL: root.appending(path: "Inbox")) }

    @Test func copiesFilesWithTheirType() throws {
        let source = root.appending(path: "Quarterly report.pdf")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("%PDF-1.4".utf8).write(to: source)
        let id = ULID()

        let file = try store.addPayloadFile(copying: source, for: id, index: 2)
        #expect(file.fileName == "2-Quarterly report.pdf")
        #expect(file.contentType == UTType.pdf.identifier)
        #expect(file.byteSize == 8)
        let copied = store.directory(for: id).appending(path: "payload").appending(path: file.fileName)
        #expect(FileManager.default.fileExists(atPath: copied.path(percentEncoded: false)))
        #expect(FileManager.default.fileExists(atPath: source.path(percentEncoded: false)))   // a copy, not a move
    }

    @Test func writesDataPayloads() throws {
        let id = ULID()
        let file = try store.addPayload(Data([0x89, 0x50, 0x4E, 0x47]), fileName: "0-screenshot.png", contentType: .png, for: id)
        #expect(file == PayloadFile(fileName: "0-screenshot.png", contentType: "public.png", byteSize: 4))

        // A capture discarded before commit leaves nothing behind.
        try store.discard(id)
        #expect(!FileManager.default.fileExists(atPath: store.directory(for: id).path(percentEncoded: false)))
    }
}

struct FileTitleTests {
    @Test(arguments: [
        ("0-Q3 report.pdf", "Q3 report"),
        ("12-Kyoto itinerary.final.docx", "Kyoto itinerary.final"),
        ("Lease agreement.pdf", "Lease agreement"),
        ("0-2024-tax-return.pdf", "2024-tax-return"),
    ])
    func filesAreTitledByTheirName(fileName: String, title: String) {
        #expect(PayloadFile(fileName: fileName, contentType: "com.adobe.pdf").displayName == title)
    }

    @Test(arguments: ["0-IMG_1234.HEIC", "1-PXL_20261009_101500.jpg", "0-image.png", "0-.pdf", "DSC01234.JPG"])
    func meaninglessNamesAreSkipped(fileName: String) {
        #expect(PayloadFile(fileName: fileName, contentType: "public.data").displayName == nil)
    }

    @Test func aSharedFileGetsItsNameAsTitle() {
        var content = SharedContent(files: [PayloadFile(fileName: "0-Q3 report.pdf", contentType: "com.adobe.pdf")])
        content.useFileNameAsTitle()
        #expect(content.title == "Q3 report")

        // A page's own title, or a link, wins over the file name.
        var titled = SharedContent(title: "Report", files: content.files)
        titled.useFileNameAsTitle()
        #expect(titled.title == "Report")
        var linked = SharedContent(url: URL(string: "https://example.com/r.pdf"), files: content.files)
        linked.useFileNameAsTitle()
        #expect(linked.title == nil)
    }
}
