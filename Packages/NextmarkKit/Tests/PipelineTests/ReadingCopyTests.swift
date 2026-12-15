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
import Synchronization
import Testing
import UniformTypeIdentifiers
import Model
import Capture
import Library
import Extraction
@testable import Pipeline

/// Reading copies (Docs/release_1.1.0.md §5.13, O1).
struct ReadingCopyTests {
    static let paragraphs = (1...8).map { number in
        "Paragraph \(number) of the long read, with enough words in it, and commas too, to be the article and not the page around it."
    }
    static let article = URL(string: "https://blog.example.com/posts/long-read")!

    static func page(paragraphs: [String] = paragraphs, extra: String = "") -> String {
        """
        <html lang="en"><head><title>The Long Read</title><script src="https://cdn.example.com/app.js"></script></head>
        <body><nav><a href="/">Home</a></nav><article><h1>The Long Read</h1>
        \(paragraphs.map { "<p>\($0)</p>" }.joined(separator: "\n"))
        <p><img src="/big.png" alt="A big picture"><img src="/broken.png" alt="Not a picture"></p>
        \(extra)
        <iframe src="https://video.example.com/embed/1"></iframe>
        </article></body></html>
        """
    }

    static func png(width: Int, height: Int) -> Data {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        context.setFillColor(CGColor(red: 0.9, green: 0.4, blue: 0.1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height / 3))
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        _ = CGImageDestinationFinalize(destination)
        return data as Data
    }

    /// The article's page, a large picture, and a "picture" that isn't one.
    static func site(page: String = page(), status: Int = 200) -> StubFetcher {
        let picture = png(width: 3000, height: 1500)
        return StubFetcher { url in
            switch url.path() {
            case "/big.png":
                return FetchedResource(data: picture, mimeType: "image/png", finalURL: url)
            case "/broken.png":
                return FetchedResource(data: Data("<html>not found</html>".utf8), mimeType: "text/html", finalURL: url)
            default:
                return FetchedResource(
                    data: Data(page.utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url, statusCode: status,
                    etag: "\"abc\"", lastModified: "Mon, 07 Dec 2026 09:00:00 GMT"
                )
            }
        }
    }

    static func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "ReadingCopyTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func aCopyKeepsTheArticleAndItsPicturesMadeSmaller() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let now = Date(timeIntervalSince1970: 1_796_000_000)
        let copy = try #require(try await ReadingCopyMaker(fetcher: Self.site()).make(
            url: Self.article, itemDirectory: directory, header: .init(byline: "Ann Lee", siteName: "Example Blog"), now: now
        ))
        #expect(copy.title == "The Long Read")
        #expect(copy.imageCount == 1)
        #expect(copy.etag == "\"abc\"")
        #expect(copy.lastModified == "Mon, 07 Dec 2026 09:00:00 GMT")
        #expect(copy.fromSafari == false)
        #expect(copy.wordCount > 150)

        let reader = ReadingCopy.directory(inItemDirectory: directory)
        let html = try String(contentsOf: reader.appending(path: ReadingCopy.documentName), encoding: .utf8)
        for paragraph in Self.paragraphs { #expect(html.contains(paragraph)) }
        #expect(html.contains("<img src=\"images/0.jpg\" width=\"1600\" height=\"800\" alt=\"A big picture\""))
        #expect(!html.contains("Not a picture"))
        #expect(!html.contains("<script"))
        #expect(!html.contains("<iframe"))
        #expect(!html.contains("Home"))
        #expect(html.contains("Ann Lee"))

        let picture = try Data(contentsOf: reader.appending(path: "images/0.jpg"))
        let source = try #require(CGImageSourceCreateWithData(picture as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 1600)
        #expect(ReadingCopy.load(fromItemDirectory: directory) == copy)
        #expect(ReadingCopy.document(inItemDirectory: directory) != nil)
        // Nothing left from making it.
        let left = try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))
        #expect(left == [ReadingCopy.directoryName])
    }

    /// A figure drawn as SVG is kept as it came, sized, and shown from the copy's folder.
    @Test func aCopyKeepsADrawnFigure() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let svg = #"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 900 450"><rect width="900" height="450"/></svg>"#
        let page = Self.page(extra: #"<figure><img src="/diagram.svg" alt="Diagram"></figure>"#)
        let fetcher = StubFetcher { url in
            switch url.path() {
            case "/diagram.svg": FetchedResource(data: Data(svg.utf8), mimeType: "image/svg+xml", finalURL: url)
            case "/big.png", "/broken.png": FetchedResource(data: Data(), mimeType: "text/html", finalURL: url, statusCode: 404)
            default: FetchedResource(data: Data(page.utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url)
            }
        }
        let copy = try #require(try await ReadingCopyMaker(fetcher: fetcher).make(url: Self.article, itemDirectory: directory))
        #expect(copy.imageCount == 1)
        let reader = ReadingCopy.directory(inItemDirectory: directory)
        let html = try String(contentsOf: reader.appending(path: ReadingCopy.documentName), encoding: .utf8)
        #expect(html.contains(#"<img src="images/2.svg" width="900" height="450" alt="Diagram""#))
        #expect(try Data(contentsOf: reader.appending(path: "images/2.svg")) == Data(svg.utf8))
    }

    /// A chart the page drew, kept in Safari's page as a picture in its address: read from
    /// there, nothing fetched for it.
    @Test func aChartSafariKeptIsInTheCopy() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let svg = #"<svg xmlns="http://www.w3.org/2000/svg" width="600" height="300"><rect style="fill:rgb(0, 113, 227)" width="600" height="300"/></svg>"#
        let address = "data:image/svg+xml;charset=utf-8," + (svg.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
        let shown = Self.page(extra: #"<figure><img data-laterwise-drawing="" src="\#(address)" width="600" height="300" alt="Speed"></figure>"#)
        try Data(shown.utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName))
        let copy = try #require(try await ReadingCopyMaker(fetcher: Self.site(page: shown)).make(url: Self.article, itemDirectory: directory))
        #expect(copy.fromSafari)
        // The figures the page had drawn, as a later page from Safari is compared with.
        #expect(copy.drawingCount == 1)
        let reader = ReadingCopy.directory(inItemDirectory: directory)
        let html = try String(contentsOf: reader.appending(path: ReadingCopy.documentName), encoding: .utf8)
        let file = try #require(html.firstMatch(of: /src="images\/([0-9]+\.svg)" width="600" height="300" alt="Speed"/)?.output.1)
        #expect(try Data(contentsOf: reader.appending(path: "images/\(file)")) == Data(svg.utf8))
        let png = try #require(ReadingCopyMaker.decodeDataAddress("data:image/png;base64,iVBORw0KGgo="))
        #expect((png.data, png.mimeType) == (Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]), "image/png"))
        #expect(ReadingCopyMaker.decodeDataAddress("data:text/html,<p>") == nil)
    }

    @Test func safarisPageIsUsedThenNotKept() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        // Signed in, Safari showed the whole article; a plain request gets the paywall.
        let shown = Self.page(extra: "<p>Only for subscribers: the ending, which is the best part of the whole long read.</p>")
        try Data(shown.utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName))
        let paywall = "<html><head><title>Subscribe to read</title></head><body><p>Subscribe.</p></body></html>"
        let copy = try #require(try await ReadingCopyMaker(fetcher: Self.site(page: paywall)).make(url: Self.article, itemDirectory: directory))
        #expect(copy.fromSafari)
        let html = try String(contentsOf: ReadingCopy.directory(inItemDirectory: directory).appending(path: ReadingCopy.documentName), encoding: .utf8)
        #expect(html.contains("Only for subscribers"))
        #expect(!FileManager.default.fileExists(atPath: directory.appending(path: ReadingCopy.sourcePageName).path(percentEncoded: false)))
    }

    @Test func aPageThatIsntAnArticleGetsNoCopy() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let short = "<html><body><p>Back soon.</p></body></html>"
        #expect(try await ReadingCopyMaker(fetcher: Self.site(page: short)).make(url: Self.article, itemDirectory: directory) == nil)
        #expect(try await ReadingCopyMaker(fetcher: Self.site(status: 404)).make(url: Self.article, itemDirectory: directory) == nil)
        #expect(ReadingCopy.document(inItemDirectory: directory) == nil)
    }

    @Test func aServerErrorIsTriedAgainLater() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        await #expect(throws: ReadingCopyMaker.TemporaryFailure(statusCode: 503)) {
            try await ReadingCopyMaker(fetcher: Self.site(status: 503)).make(url: Self.article, itemDirectory: directory)
        }
    }

    /// Another page handed over with the item's link (Safari moved on to a Medium story
    /// from dev.to's): it isn't made the item's copy. Its highlights stay found, and the
    /// item's own page is read instead.
    @Test func anotherPagesHTMLNeverBecomesTheCopy() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let highlight = TextQuote(exact: "Paragraph 3 of the long read, with enough words in it")
        _ = try await ReadingCopyMaker(fetcher: Self.site()).make(
            url: Self.article, itemDirectory: directory, highlights: ["h1": highlight]
        )
        let story = (1...8).map { "Line \($0) of another story entirely, about an old computer brought back to life by one fix." }
        let other = Self.page(paragraphs: story)
        try Data(other.utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName))
        let copy = try #require(try await ReadingCopyMaker(fetcher: Self.site()).make(
            url: Self.article, itemDirectory: directory, highlights: ["h1": highlight]
        ))
        #expect(!copy.fromSafari)
        #expect(copy.placements?["h1"] == nil)
        let html = try String(contentsOf: ReadingCopy.directory(inItemDirectory: directory).appending(path: ReadingCopy.documentName), encoding: .utf8)
        #expect(html.contains("Paragraph 3 of the long read"))
        #expect(!html.contains("another story entirely"))
        #expect(!FileManager.default.fileExists(atPath: directory.appending(path: ReadingCopy.sourcePageName).path(percentEncoded: false)))

        // A page naming another site as its address, with no highlights to tell by.
        let fresh = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: fresh) }
        let named = other.replacingOccurrences(
            of: "<title>", with: "<meta content=\"https://someone.medium.com/a-story\" property=\"og:url\"><title>"
        )
        try Data(named.utf8).write(to: fresh.appending(path: ReadingCopy.sourcePageName))
        let own = try #require(try await ReadingCopyMaker(fetcher: Self.site()).make(url: Self.article, itemDirectory: fresh))
        #expect(!own.fromSafari)
        // The address a page names, and a site whatever its "www.".
        #expect(ReadingCopyMaker.ownAddress(in: named)?.host() == "someone.medium.com")
        #expect(ReadingCopyMaker.site(of: URL(string: "https://www.Blog.example.com/x")!) == "blog.example.com")
    }

    /// A copy made from another page, longer than the item's article: Refresh Copy puts
    /// the article in its place, though it's much shorter, since the copy holds none of
    /// it. A paywall's teaser, whose words the copy holds, still doesn't.
    @Test func aCopyOfAnotherPageIsReplacedOnRefresh() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let story = (1...30).map { "Line \($0) of another story entirely, about an old computer brought back to life by one fix." }
        try Data(Self.page(paragraphs: story).utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName))
        _ = try await ReadingCopyMaker(fetcher: Self.site()).make(url: Self.article, itemDirectory: directory)
        let wrong = try #require(ReadingCopy.load(fromItemDirectory: directory))
        #expect(wrong.fromSafari)

        let teaser = Self.page(paragraphs: Array(story.prefix(8)))
        let kept = try await ReadingCopyMaker(fetcher: Self.site(page: teaser)).update(
            url: Self.article, itemDirectory: directory, previous: wrong
        )
        #expect(kept == .kept)

        let refreshed = try await ReadingCopyMaker(fetcher: Self.site()).update(
            url: Self.article, itemDirectory: directory, previous: wrong
        )
        guard case .made(let copy) = refreshed else {
            Issue.record("The article wasn't put in place: \(refreshed)")
            return
        }
        #expect(!copy.fromSafari)
        let html = try String(contentsOf: ReadingCopy.directory(inItemDirectory: directory).appending(path: ReadingCopy.documentName), encoding: .utf8)
        #expect(html.contains("Paragraph 3 of the long read"))
    }

    @Test func aCopyIsMadeAgainInPlaceOfTheOldOne() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        _ = try await ReadingCopyMaker(fetcher: Self.site()).make(url: Self.article, itemDirectory: directory)
        let changed = Self.paragraphs.map { $0.replacingOccurrences(of: "long read", with: "longer read") }
        let copy = try #require(try await ReadingCopyMaker(fetcher: Self.site(page: Self.page(paragraphs: changed)))
            .make(url: Self.article, itemDirectory: directory))
        #expect(copy.imageCount == 1)
        let html = try String(contentsOf: ReadingCopy.directory(inItemDirectory: directory).appending(path: ReadingCopy.documentName), encoding: .utf8)
        #expect(html.contains("longer read"))
    }

    /// Words the page holds that the copy leaves out, four times the article's: a block
    /// the Reader takes for the page's furniture.
    static let leftOut = "<div class=\"related-widget\">" + (0..<32).map {
        "<p>Teaser \($0): a story the copy leaves out, with enough words in it, and commas too, to count as text.</p>"
    }.joined() + "</div>"

    @Test func aCopyMuchShorterThanThePageLooksIncomplete() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let short = try #require(try await ReadingCopyMaker(fetcher: Self.site(page: Self.page(extra: Self.leftOut)))
            .make(url: Self.article, itemDirectory: directory))
        #expect(short.looksIncomplete == true)
        #expect(!short.isComplete)
        #expect(ReadingCopy.load(fromItemDirectory: directory)?.looksIncomplete == true)

        // As long as the page's text: whole.
        let whole = try #require(try await ReadingCopyMaker(fetcher: Self.site()).make(url: Self.article, itemDirectory: directory))
        #expect(whole.looksIncomplete == nil)
        #expect(whole.isComplete)
    }

    @Test func aShortCopyFromSafarisPageGivesWayToTheWholePage() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        // Safari's page made a short copy; the page fetched holds all of the article.
        try Data(Self.page(extra: Self.leftOut).utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName))
        let all = Array(repeating: Self.paragraphs, count: 5).enumerated()
            .flatMap { part, paragraphs in paragraphs.map { "Part \(part + 1). \($0)" } }
        let copy = try #require(try await ReadingCopyMaker(fetcher: Self.site(page: Self.page(paragraphs: all)))
            .make(url: Self.article, itemDirectory: directory))
        #expect(!copy.fromSafari)
        #expect(copy.isComplete)
        let html = try String(contentsOf: ReadingCopy.directory(inItemDirectory: directory).appending(path: ReadingCopy.documentName), encoding: .utf8)
        #expect(html.contains("Part 5."))
    }

    @Test func aPageSayingTooLittleIsntJudged() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.page(), baseURL: Self.article))
        #expect(!ReadingCopyMaker.looksIncomplete(article, comparedWith: "A short excerpt."))
        #expect(!ReadingCopyMaker.looksIncomplete(article, comparedWith: nil))
        #expect(ReadingCopyMaker.looksIncomplete(article, comparedWith: String(repeating: "Many more words than the copy has. ", count: 200)))
    }

    @Test func aCopyMadeAnOlderWayIsntWhole() {
        let copy = ReadingCopy(
            version: ReadingCopy.currentVersion - 1, sourceURL: Self.article, madeAt: Date(), wordCount: 900, imageCount: 0, byteSize: 1
        )
        #expect(!copy.isComplete)
    }

    @Test func savedArticlesGetACopyThroughThePipeline() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: Self.article)
        try await harness.capture(envelope, now: now)
        await harness.runner(fetcher: Self.site()).drain(now: now)

        let id = envelope.id.rawValue
        let attachments = try await harness.repository.attachments(forItem: id)
        let copy = try #require(attachments.first { $0.role == .archive })
        #expect(copy.id == "\(id)-reader")
        #expect(copy.fileName == "reader/index.html")
        #expect(copy.syncPolicy == .never)
        #expect(ReadingCopy.document(inItemDirectory: harness.itemsDirectory.appending(path: id)) != nil)
        #expect(try await harness.queue.count() == 0)
    }

    /// Articles saved before 1.1.0 (or on another device) get a copy on Wi-Fi, once (O3).
    @Test func articlesWithoutACopyHereGetOneLater() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let article = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: Self.article)
        try await harness.capture(article, now: now)
        let runner = harness.runner(fetcher: Self.site())
        await runner.drain(now: now)
        let directory = harness.itemsDirectory.appending(path: article.id.rawValue)
        #expect(await runner.requeueMissingReadingCopies(now: now) == 0)

        // No copy on this device: one is queued, made, and not queued again.
        try FileManager.default.removeItem(at: ReadingCopy.directory(inItemDirectory: directory))
        #expect(await runner.requeueMissingReadingCopies(now: now) == 1)
        #expect(await runner.requeueMissingReadingCopies(now: now) == 0)
        await runner.drain(now: now)
        #expect(ReadingCopy.document(inItemDirectory: directory) != nil)
        #expect(await runner.requeueMissingReadingCopies(now: now) == 0)

        // A page that isn't an article to read isn't tried again.
        let short = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://blog.example.com/posts/short")!)
        try await harness.capture(short, now: now)
        await harness.runner(fetcher: Self.site(page: "<html><body><p>Back soon.</p></body></html>")).drain(now: now)
        #expect(ReadingCopy.document(inItemDirectory: harness.itemsDirectory.appending(path: short.id.rawValue)) == nil)
        #expect(await runner.requeueMissingReadingCopies(now: now) == 0)

        // Nor one in the Trash.
        try FileManager.default.removeItem(at: ReadingCopy.directory(inItemDirectory: directory))
        try await harness.repository.setStatus(.trashed, forItem: article.id.rawValue, now: now)
        #expect(await runner.requeueMissingReadingCopies(now: now) == 0)
    }

    @Test func onlyArticlesWantACopy() {
        func item(_ url: String, kind: ItemKind = .link, semantic: SemanticKind? = nil) -> ItemRecord {
            var item = ItemRecord(envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: url)), now: Date())
            item.kind = kind
            item.semanticKind = semantic
            return item
        }
        #expect(item("https://blog.example.com/post").wantsReadingCopy)
        #expect(item("https://news.example.com/a", semantic: .article).wantsReadingCopy)
        #expect(!item("https://www.youtube.com/watch?v=1").wantsReadingCopy)
        #expect(!item("https://m.bilibili.com/video/1").wantsReadingCopy)
        #expect(!item("https://www.google.com/maps/place/x").wantsReadingCopy)
        // A PDF's link keeps its PDF, whatever it is.
        #expect(item("https://example.com/paper.pdf").wantsReadingCopy)
        #expect(item("https://arxiv.org/pdf/2612.11252").wantsReadingCopy)
        #expect(item("https://example.com/ticket.pdf", semantic: .ticket).wantsReadingCopy)
        #expect(!item("https://example.com/photo.jpg").wantsReadingCopy)
        #expect(!item("https://shop.example.com/chair", semantic: .product).wantsReadingCopy)
        #expect(!item("ftp://example.com/file").wantsReadingCopy)
        #expect(!item("https://example.com/a", kind: .note).wantsReadingCopy)
    }

    static let pdf = Data("%PDF-1.7\n1 0 obj << /Type /Catalog >> endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n".utf8)

    /// A PDF's link keeps the PDF itself, whole, to read offline (§5.17); a sign-in page
    /// in its place, or a PDF cut short, isn't kept.
    @Test func aPDFsLinkKeepsThePDF() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let paper = URL(string: "https://arxiv.org/pdf/2612.11252")!
        let fetcher = StubFetcher { url in FetchedResource(data: Self.pdf, mimeType: "application/pdf", finalURL: url, etag: "\"v1\"") }
        let copy = try #require(try await ReadingCopyMaker(fetcher: fetcher).make(
            url: paper, itemDirectory: directory, header: .init(title: "A Paper", siteName: "arXiv")
        ))
        #expect(copy.isPDF == true)
        #expect(copy.title == "A Paper")
        #expect(copy.byteSize == Int64(Self.pdf.count))
        #expect(try Data(contentsOf: try #require(ReadingCopy.pdf(inItemDirectory: directory))) == Self.pdf)
        #expect(ReadingCopy.document(inItemDirectory: directory) == nil)
        #expect(ReadingCopy.isKept(inItemDirectory: directory))
        #expect(ReadingCopy.load(fromItemDirectory: directory)?.isPDF == true)

        let elsewhere = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: elsewhere) }
        let signIn = StubFetcher { url in
            FetchedResource(data: Data("<html><body><form>Sign in</form></body></html>".utf8), mimeType: "text/html", finalURL: url)
        }
        #expect(try await ReadingCopyMaker(fetcher: signIn).make(url: paper, itemDirectory: elsewhere) == nil)
        let cut = Self.pdf + Data(count: URLSessionPageFetcher.maxDocumentBytes)
        let tooBig = StubFetcher { url in FetchedResource(data: cut, mimeType: "application/pdf", finalURL: url) }
        #expect(try await ReadingCopyMaker(fetcher: tooBig).make(url: paper, itemDirectory: elsewhere) == nil)
        #expect(!ReadingCopy.isKept(inItemDirectory: elsewhere))
    }

    /// Settings › Offline Copies lists each copy with its size, and deletes those chosen;
    /// a copy deleted there isn't made again by itself (§5.17).
    @Test func offlineCopiesAreListedAndDeletedOneByOne() async throws {
        let items = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: items) }
        let first = items.appending(path: "01A", directoryHint: .isDirectory)
        let second = items.appending(path: "01B", directoryHint: .isDirectory)
        let empty = items.appending(path: "01C", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        _ = try await ReadingCopyMaker(fetcher: Self.site()).make(
            url: Self.article, itemDirectory: first, header: .init(title: "The Long Read", siteName: "The Blog")
        )
        let fetcher = StubFetcher { url in FetchedResource(data: Self.pdf, mimeType: "application/pdf", finalURL: url) }
        _ = try await ReadingCopyMaker(fetcher: fetcher).make(url: URL(string: "https://www.example.org/a.pdf")!, itemDirectory: second)

        let copies = ReadingCopyStorage.copies(in: items)
        #expect(Set(copies.map(\.id)) == ["01A", "01B"])
        let article = try #require(copies.first { $0.id == "01A" })
        #expect(article.title == "The Long Read")
        #expect(article.siteName == "The Blog")
        #expect(article.host == "blog.example.com")
        #expect(!article.isPDF)
        #expect(article.byteSize > 0)
        let document = try #require(copies.first { $0.id == "01B" })
        #expect(document.isPDF)
        #expect(document.host == "example.org")
        #expect(copies.reduce(Int64(0)) { $0 + $1.byteSize } == ReadingCopyStorage.size(in: items))

        let freed = ReadingCopyStorage.remove(itemIDs: ["01B", "../01A", ""], in: items)
        #expect(freed == document.byteSize)
        #expect(ReadingCopyStorage.copies(in: items).map(\.id) == ["01A"])
        #expect(ReadingCopy.wasRemoved(inItemDirectory: second))
        #expect(!ReadingCopy.wasRemoved(inItemDirectory: first))
    }

    /// A copy deleted in Settings isn't queued again by itself; Make Offline Copy makes it,
    /// and then it's kept as any other.
    @Test func aCopyDeletedByHandIsntMadeAgainByItself() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let article = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: Self.article)
        try await harness.capture(article, now: now)
        let runner = harness.runner(fetcher: Self.site())
        await runner.drain(now: now)
        let directory = harness.itemsDirectory.appending(path: article.id.rawValue)
        #expect(ReadingCopy.document(inItemDirectory: directory) != nil)

        ReadingCopyStorage.remove(itemIDs: [article.id.rawValue], in: harness.itemsDirectory)
        #expect(await runner.requeueMissingReadingCopies(now: now) == 0)

        #expect(await runner.refreshReadingCopy(itemID: article.id.rawValue, now: now) == .made)
        #expect(ReadingCopy.document(inItemDirectory: directory) != nil)
        #expect(!ReadingCopy.wasRemoved(inItemDirectory: directory))
    }

    /// A PDF's link is downloaded once: the PDF Extract fetched is the one kept to read
    /// offline, not fetched again for its copy (§5.17).
    @Test func aPDFsLinkIsDownloadedOnce() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let report = URL(string: "https://reports.example.com/annual-2026.pdf")!
        let fetches = Mutex(0)
        let fetcher = StubFetcher { url in
            if url == report { fetches.withLock { $0 += 1 } }
            return FetchedResource(data: Self.pdf, mimeType: "application/pdf", finalURL: url)
        }
        let saved = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: report)
        try await harness.capture(saved, now: now)
        await harness.runner(fetcher: fetcher).drain(now: now)

        let directory = harness.itemsDirectory.appending(path: saved.id.rawValue)
        #expect(try Data(contentsOf: try #require(ReadingCopy.pdf(inItemDirectory: directory))) == Self.pdf)
        #expect(!FileManager.default.fileExists(atPath: directory.appending(path: ReadingCopy.fetchedPDFName).path(percentEncoded: false)))
        #expect(fetches.withLock { $0 } == 1)
    }

    // MARK: Publishers' readers

    static let reader = URL(string: "https://dl.acm.org/doi/epdf/10.1145/3799885.3816014")!
    /// What Safari shows of a reader: PDF.js's page, its words pieces of lines.
    static let viewer = """
    <html><head><title>ACM Digital Library eReader</title></head><body><div id="viewer" class="pdfViewer">
    <div class="page" data-page-number="1"><div class="textLayer">
    \((1...80).map { "<span style=\"left: \($0)%; top: \($0)%\">Piece \($0) of a line of the paper's first page</span>" }.joined())
    </div></div></div></body></html>
    """

    /// A reader's paper is kept as its PDF, which ACM serves at /doi/pdf/, not as the viewer.
    @Test func aPublishersReaderIsKeptAsItsPapersPDF() async throws {
        let directory = try Self.temporaryDirectory()
        try Data(Self.viewer.utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName))
        let fetcher = StubFetcher { url in
            if url.path() == "/doi/pdf/10.1145/3799885.3816014" {
                return FetchedResource(data: Self.pdf, mimeType: "application/pdf", finalURL: url)
            }
            return FetchedResource(data: Data(Self.viewer.utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url)
        }
        let copy = try #require(try await ReadingCopyMaker(fetcher: fetcher).make(url: Self.reader, itemDirectory: directory))
        #expect(copy.isPDF == true)
        #expect(copy.sourceURL == Self.reader)
        #expect(!FileManager.default.fileExists(atPath: directory.appending(path: ReadingCopy.sourcePageName).path(percentEncoded: false)))
    }

    /// No PDF for the app (ACM turns it away): the full text as a page, ACM's /doi/fullHtml/.
    @Test func aReadersPaperIsElseItsFullTextPage() async throws {
        let directory = try Self.temporaryDirectory()
        let fetcher = StubFetcher { url in
            switch url.path() {
            case "/doi/fullHtml/10.1145/3799885.3816014":
                return FetchedResource(data: Data(Self.page().utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url)
            default:
                return FetchedResource(data: Data("<title>Just a moment...</title>".utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url, statusCode: 403)
            }
        }
        let copy = try #require(try await ReadingCopyMaker(fetcher: fetcher).make(url: Self.reader, itemDirectory: directory))
        #expect(copy.isPDF != true)
        #expect(copy.wordCount > 100)
    }

    /// Neither: the viewer Safari showed makes no copy (its pieces of lines aren't an
    /// article), and the item opens as the page.
    @Test func aPDFViewersPageMakesNoCopy() async throws {
        let directory = try Self.temporaryDirectory()
        try Data(Self.viewer.utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName))
        let fetcher = StubFetcher { url in
            FetchedResource(data: Data(Self.viewer.utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url)
        }
        #expect(ReaderHTML.isPDFViewer(Self.viewer))
        #expect(!ReaderHTML.isPDFViewer(Self.page()))
        #expect(try await ReadingCopyMaker(fetcher: fetcher).make(url: Self.reader, itemDirectory: directory) == nil)
    }
}
