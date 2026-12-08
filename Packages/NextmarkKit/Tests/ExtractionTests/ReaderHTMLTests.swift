//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Extraction

/// The reading copy's clean-up (Docs/release_1.1.0.md §5.13, O1).
struct ReaderHTMLTests {
    static let paragraphs = [
        "The river had been rising for three days when the town finally decided to move the library, one shelf at a time, up the hill to the old school.",
        "Volunteers came from the farms, from the factory, and from the next valley, carrying boxes of books through the rain, and nobody complained.",
        "By the fourth evening, every book was dry, stacked in classrooms, and the children had started reading them aloud to pass the time.",
        "When the water went down, the town found that it did not want the library back by the river at all; it wanted it where it was.",
        "So the school became the library, and the classrooms kept their names: the history room, the science room, the room with the piano.",
        "Years later, people still say they are going up the hill to read, though the river has not risen like that since, and probably never will.",
    ]

    static let page = """
        <!DOCTYPE html>
        <html lang="en-GB"><head><title>Moving the Library | The Valley Times</title>
        <script>window.track = function () { document.write("<p>injected</p>") }</script>
        <style>.x { color: red }</style>
        </head>
        <body>
        <header class="site-header"><nav><a href="/">Home</a> <a href="/news">News</a></nav></header>
        <div class="cookie-banner">We use cookies. <button>Accept</button></div>
        <main>
        <article>
        <h1>Moving the Library</h1>
        <div class="share-tools"><a href="https://facebook.com/share">Share</a></div>
        <p>\(paragraphs[0]) <a href="/history" onclick="track()">Its history</a>.</p>
        <p style="color: red" class="lead" onmouseover="steal()">\(paragraphs[1])</p>
        <figure><img src="data:image/gif;base64,R0lGOD" data-src="/pictures/shelves.jpg" alt="Shelves &amp; boxes" width="800"><figcaption>The shelves, on the hill.</figcaption></figure>
        <iframe src="https://ads.example.com/frame"></iframe>
        <p>\(paragraphs[2])<img src="https://www.google-analytics.com/collect?v=1" width="1" height="1"></p>
        <form action="/subscribe"><input name="email"><p>Subscribe to our newsletter</p></form>
        <p>\(paragraphs[3]) <a href="javascript:alert(1)">Never</a></p>
        <p>\(paragraphs[4])</p>
        <p>\(paragraphs[5])</p>
        <div class="comments"><h3>Comments</h3><p>First! This was a great read, thank you for writing it all down.</p></div>
        </article>
        <aside class="related"><a href="/other">Another story</a></aside>
        </main>
        <footer>© The Valley Times</footer>
        </body></html>
        """

    static let base = URL(string: "https://valley.example.com/2026/library")!

    @Test func onlyTheArticleIsKept() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.page, baseURL: Self.base))
        for paragraph in Self.paragraphs {
            #expect(article.text.contains(paragraph))
        }
        #expect(article.isReadable)
        #expect(article.heading == "Moving the Library")
        #expect(article.language == "en-GB")
        for gone in ["script", "<style", "iframe", "<form", "<input", "<button", "onclick", "onmouseover", "style=", "class="] {
            #expect(!article.html.contains(gone), "\(gone) left in the copy")
        }
        for gone in ["injected", "cookies", "Subscribe", "First!", "Another story", "Home", "Share", "©"] {
            #expect(!article.text.contains(gone), "\(gone) left in the copy")
        }
        // The title isn't said twice; links are absolute, and only to the web.
        #expect(!article.html.contains("<h1"))
        #expect(!article.html.contains("<h2>Moving the Library"))
        #expect(article.html.contains("<a href=\"https://valley.example.com/history\">Its history</a>"))
        #expect(!article.html.contains("javascript:"))
        #expect(article.text.contains("Never"))
    }

    @Test func picturesAreTheRealOnesNotTrackers() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.page, baseURL: Self.base))
        // The lazy-loaded picture's real address; not the tracking pixel or the placeholder.
        #expect(article.images == [URL(string: "https://valley.example.com/pictures/shelves.jpg")!])
        #expect(article.html.contains("<img data-lw-image=\"0\" alt=\"Shelves &amp; boxes\">"))
        #expect(article.html.contains("<figcaption>The shelves, on the hill.</figcaption>"))
        #expect(!article.html.contains("google-analytics"))
    }

    @Test func theLargestPictureOfASetIsTaken() {
        #expect(ReaderHTML.largest(inSet: "a.jpg 640w, b.jpg 1280w, c.jpg 2560w") == "b.jpg")
        #expect(ReaderHTML.largest(inSet: "a.jpg 1x, b.jpg 2x") == "b.jpg")
        #expect(ReaderHTML.largest(inSet: "huge.jpg 4000w") == "huge.jpg")
        #expect(ReaderHTML.largest(inSet: nil) == nil)
    }

    @Test func aPageThatNamesItsArticleBodyIsReadByIt() throws {
        let body = Self.paragraphs.map { "<p>\($0)</p>" }.joined()
        let html = """
            <html><body>
            <div class="promo-grid">\((0..<12).map { "<p>Teaser number \($0), with a long enough line of words to count, really.</p>" }.joined())</div>
            <div itemprop="articleBody">\(body)</div>
            </body></html>
            """
        let article = try #require(ReaderHTML.article(fromHTML: html, baseURL: Self.base))
        #expect(article.text.hasPrefix(Self.paragraphs[0]))
        #expect(!article.text.contains("Teaser"))
    }

    @Test func aListOfLinksOrAShortNoteIsNotAnArticle() {
        let links = "<html><body><ul>" + (0..<40).map { "<li><a href=\"/s/\($0)\">Story number \($0)</a></li>" }.joined() + "</ul></body></html>"
        #expect(ReaderHTML.article(fromHTML: links, baseURL: Self.base)?.isReadable != true)
        let note = "<html><body><p>Back soon.</p></body></html>"
        #expect(ReaderHTML.article(fromHTML: note, baseURL: Self.base)?.isReadable != true)
    }

    @Test func chineseAndJapaneseCountByCharacter() throws {
        let chinese = "图书馆搬到了山上的旧学校，镇上的人一箱一箱地把书搬了上去。孩子们在教室里读书，大人们在雨中来回奔走。"
        let html = "<html lang=\"zh-CN\"><body><article>" + String(repeating: "<p>\(chinese)</p>", count: 4) + "</article></body></html>"
        let article = try #require(ReaderHTML.article(fromHTML: html, baseURL: Self.base))
        #expect(article.isReadable)
        // Each character a word; the commas and full stops none.
        #expect(article.wordCount == 46 * 4)
        #expect(ReaderHTML.wordCount(of: "Read 三本书 today") == 5)
    }

    @Test func aBrokenPageIsReadAsABrowserWould() {
        let html = """
            <div><p>One <b>bold<p>Two</div><!-- <p>hidden</p> --><script>if (a < b) { x = "</div>" }</script>
            <img alt='a > b' src=pic.jpg><p>Three &amp; four&nbsp;five</p>
            """
        let root = ReaderHTML.Node.parse(html)
        let paragraphs = root.all { $0.name == "p" }.map { HTMLText.collapseWhitespace($0.textContent) }
        #expect(paragraphs == ["One bold", "Two", "Three & four five"])
        #expect(root.first { $0.name == "img" }?.attributes["alt"] == "a > b")
        #expect(root.first { $0.name == "img" }?.attributes["src"] == "pic.jpg")
        #expect(root.first { $0.name == "script" }?.textContent.contains("</div>") == true)
    }

    @Test func theCopysPageShowsItsPicturesFromItsFolder() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.page, baseURL: Self.base))
        let document = ReaderHTML.document(
            for: article, title: "Moving <the> Library", byline: "Ann Lee", siteName: "The Valley Times",
            published: Date(timeIntervalSince1970: 1_780_000_000), sourceURL: Self.base,
            images: [0: ReaderHTML.KeptImage(fileName: "0.jpg", width: 800, height: 600)]
        )
        #expect(document.hasPrefix("<!DOCTYPE html>"))
        #expect(document.contains("<html lang=\"en-GB\">"))
        #expect(document.contains("<title>Moving &lt;the&gt; Library</title>"))
        #expect(document.contains("<img src=\"images/0.jpg\" width=\"800\" height=\"600\" alt=\"Shelves &amp; boxes\" loading=\"lazy\">"))
        #expect(document.contains("Ann Lee"))
        #expect(document.contains("<time datetime=\"2026-"))
        #expect(!document.contains("data-lw-image"))
        #expect(!document.contains("<script"))

        let withoutPictures = ReaderHTML.document(
            for: article, title: "T", byline: nil, siteName: nil, published: nil, sourceURL: Self.base, images: [:]
        )
        #expect(!withoutPictures.contains("<img"))
    }

    // MARK: Pictures

    static func picture(width: Int, height: Int, type: UTType = .png, alpha: Bool = false) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: (alpha ? CGImageAlphaInfo.premultipliedLast : CGImageAlphaInfo.noneSkipLast).rawValue
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.8, alpha: alpha ? 0.5 : 1))
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data as CFMutableData, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test func largePicturesAreMadeSmaller() throws {
        let made = try #require(ReaderPicture.make(from: Self.picture(width: 3200, height: 2000)))
        #expect(made.width == 1600)
        #expect(made.height == 1000)
        #expect(made.fileExtension == "jpg")
        // One with see-through parts stays a PNG.
        let clear = try #require(ReaderPicture.make(from: Self.picture(width: 2400, height: 2400, alpha: true)))
        #expect(clear.fileExtension == "png")
        #expect(max(clear.width, clear.height) == 1600)
    }

    @Test func smallPicturesAreKeptAsTheyCame() throws {
        let data = try Self.picture(width: 400, height: 300, type: .jpeg)
        let made = try #require(ReaderPicture.make(from: data))
        #expect(made.data == data)
        #expect(made.fileExtension == "jpg")
        #expect(ReaderPicture.make(from: Data("not a picture".utf8)) == nil)
    }
}
