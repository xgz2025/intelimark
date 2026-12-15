//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Extraction
import Foundation
import Model

/// Makes an article's reading copy (Docs/release_1.1.0.md §5.13, O1): the article alone,
/// from the page Safari showed when saved there, else fetched; its pictures fetched and
/// made smaller; kept in the item's `reader/` folder.
public struct ReadingCopyMaker: Sendable {
    /// At most this much an article, its pictures included.
    public static let maxBytes: Int64 = 15_000_000
    public static let maxImages = 60
    /// Pictures fetched side by side.
    static let parallelFetches = 4

    /// What a page's details give the copy's header.
    public struct Header: Sendable, Equatable {
        public var title: String?
        public var byline: String?
        public var siteName: String?
        public var published: Date?

        public init(title: String? = nil, byline: String? = nil, siteName: String? = nil, published: Date? = nil) {
            self.title = title
            self.byline = byline
            self.siteName = siteName
            self.published = published
        }
    }

    /// The page couldn't be read now (a server error, too many requests): try again later.
    public struct TemporaryFailure: Error, Equatable {
        public var statusCode: Int
    }

    let fetcher: any PageFetcher

    public init(fetcher: any PageFetcher = URLSessionPageFetcher()) {
        self.fetcher = fetcher
    }

    /// What an update found (O5).
    public enum Update: Sendable, Equatable {
        /// A new copy, in place of the old.
        case made(ReadingCopy)
        /// The site says the page is the same, or its article's words are.
        case unchanged
        /// The page isn't one to replace the copy with now (a sign-in or error page, an
        /// article much shorter than the copy's): the copy stays.
        case kept
    }

    /// An updated article may be this much shorter than its copy, and no more: a page
    /// that lost most of its words is more likely a paywall than an edit.
    static let shortestUpdate = 0.7

    /// Makes the copy of the page at `url` in `itemDirectory/reader/`, in place of any
    /// before it. Returns it, or nil where the page isn't an article to read (a sign-in,
    /// a list of links, a page that's gone). Throws where it couldn't be read now.
    /// - Parameter highlights: the item's highlights by ID, found again in the new copy (O6).
    /// - Parameter pageText: the page's text found when the article was saved, to tell a
    ///   copy that missed part of the article.
    public func make(
        url: URL, itemDirectory: URL, header: Header = Header(), highlights: [String: TextQuote] = [:],
        pageText: String? = nil, now: Date = Date()
    ) async throws -> ReadingCopy? {
        let fileManager = FileManager.default
        // A PDF's link whose PDF Extract fetched: kept as it is, not downloaded again.
        let fetchedPDF = itemDirectory.appending(path: ReadingCopy.fetchedPDFName)
        if let data = try? Data(contentsOf: fetchedPDF, options: .mappedIfSafe) {
            defer { try? fileManager.removeItem(at: fetchedPDF) }
            let page = FetchedResource(data: data, mimeType: "application/pdf", finalURL: url)
            if Self.isPDF(page) {
                return try writePDF(page, url: url, header: header, itemDirectory: itemDirectory, now: now)
            }
        }
        let sourcePage = itemDirectory.appending(path: ReadingCopy.sourcePageName)
        // A publisher's reader (ACM's eReader): the paper's PDF, else its full text as a page.
        // The reader's own page is a PDF viewer, which makes no article.
        if PaperLink.isReader(url) {
            let files = PaperLink.readerFiles(for: url)
            if let pdf = files.pdf, let page = try? await fetcher.fetchArticle(pdf, changedSince: PageValidators()), Self.isPDF(page) {
                try? fileManager.removeItem(at: sourcePage)
                return try writePDF(page, url: url, header: header, itemDirectory: itemDirectory, now: now)
            }
            if let full = files.fullText, let page = try? await fetcher.fetchArticle(full, changedSince: PageValidators()),
               Self.isPage(page), let text = page.text, !ReaderHTML.isPDFViewer(text),
               let found = ReaderHTML.article(fromHTML: text, baseURL: page.finalURL), Self.isArticle(found) {
                let copy = try await write(
                    found, url: url, pageURL: page.finalURL, validators: PageValidators(etag: page.etag, lastModified: page.lastModified),
                    fromSafari: false, header: header, previous: ReadingCopy.load(fromItemDirectory: itemDirectory),
                    highlights: highlights, incomplete: false, itemDirectory: itemDirectory, now: now
                )
                try? fileManager.removeItem(at: sourcePage)
                return copy
            }
        }
        var pageURL = url
        var validators = PageValidators()
        var fromSafari = false
        let safariPage = (try? Data(contentsOf: sourcePage)).flatMap { String(data: $0, encoding: .utf8) }
        if safariPage != nil { fromSafari = true }
        // Safari's page is kept until it's made into a copy or found not to be an
        // article; not when the copy couldn't be finished now, to try it again.
        var settled = false
        defer { if settled, safariPage != nil { try? fileManager.removeItem(at: sourcePage) } }
        var article = safariPage.flatMap { ReaderHTML.isPDFViewer($0) ? nil : ReaderHTML.article(fromHTML: $0, baseURL: url) }
        // Safari's page is the item's only if it says so and keeps its highlights: one that
        // names another site, or loses words the copy holds, is another page saved with
        // this one's link; the item's own page is fetched instead.
        if let safariPage, let found = article,
           !Self.isSamePage(safariPage, article: found, url: url, itemDirectory: itemDirectory, highlights: highlights) {
            article = nil
        }
        // What the copy is measured against: the article's text as the page holds it.
        var reference = article == nil ? pageText : safariPage.flatMap(Self.pageText(of:)) ?? pageText
        if let found = article, found.isReadable {
            // Safari's page made a short copy: the page fetched may hold the whole article.
            if Self.looksIncomplete(found, comparedWith: reference),
               let page = try? await fetcher.fetchArticle(url, changedSince: PageValidators()), Self.isPage(page),
               let fetchedText = page.text, !ReaderHTML.isPDFViewer(fetchedText),
               let fetched = ReaderHTML.article(fromHTML: fetchedText, baseURL: page.finalURL),
               Self.isArticle(fetched), ReaderHTML.weightedLength(of: fetched.text) > ReaderHTML.weightedLength(of: found.text) {
                pageURL = page.finalURL
                validators = PageValidators(etag: page.etag, lastModified: page.lastModified)
                fromSafari = false
                article = fetched
                reference = page.text.flatMap(Self.pageText(of:)) ?? reference
            }
        } else {
            let page = try await fetcher.fetchArticle(url, changedSince: PageValidators())
            if page.statusCode == 429 || page.statusCode >= 500 { throw TemporaryFailure(statusCode: page.statusCode) }
            // A PDF's link: the PDF itself, kept whole to read offline.
            if Self.isPDF(page) {
                settled = true
                return try writePDF(page, url: url, header: header, itemDirectory: itemDirectory, now: now)
            }
            guard Self.isPage(page) else {
                settled = true
                return nil
            }
            pageURL = page.finalURL
            validators = PageValidators(etag: page.etag, lastModified: page.lastModified)
            fromSafari = false
            article = page.text.flatMap { ReaderHTML.isPDFViewer($0) ? nil : ReaderHTML.article(fromHTML: $0, baseURL: page.finalURL) }
            reference = page.text.flatMap(Self.pageText(of:)) ?? pageText
        }
        guard let article, Self.isArticle(article) else {
            settled = true
            return nil
        }
        // A copy from Safari's page notes how many figures that page had drawn, so that a
        // later page from Safari replaces it only when it has drawn more (`Ingestor`).
        let pageDrawings = fromSafari ? safariPage.map(ReadingCopy.drawingCount(inPage:)) : nil
        let copy = try await write(
            article, url: url, pageURL: pageURL, validators: validators, fromSafari: fromSafari, header: header,
            previous: ReadingCopy.load(fromItemDirectory: itemDirectory), highlights: highlights,
            incomplete: Self.looksIncomplete(article, comparedWith: reference), pageDrawings: pageDrawings,
            itemDirectory: itemDirectory, now: now
        )
        settled = true
        return copy
    }

    /// Asks the site whether the article changed since its copy (its `ETag` or
    /// `Last-Modified`), then whether its words did, and makes a new copy only for an
    /// article as long as the old one, more or less. Throws where it couldn't be read now.
    public func update(
        url: URL, itemDirectory: URL, previous: ReadingCopy, header: Header = Header(),
        highlights: [String: TextQuote] = [:], pageText: String? = nil, now: Date = Date()
    ) async throws -> Update {
        let page = try await fetcher.fetchArticle(url, changedSince: PageValidators(etag: previous.etag, lastModified: previous.lastModified))
        var checked = previous
        checked.checkedAt = now
        if page.statusCode == 304 {
            try checked.save(inItemDirectory: itemDirectory)
            return .unchanged
        }
        if page.statusCode == 429 || page.statusCode >= 500 { throw TemporaryFailure(statusCode: page.statusCode) }
        guard Self.isPage(page), let text = page.text, !ReaderHTML.isPDFViewer(text),
              let article = ReaderHTML.article(fromHTML: text, baseURL: page.finalURL),
              Self.isArticle(article)
        else {
            try checked.save(inItemDirectory: itemDirectory)
            return .kept
        }
        if ReadingCopy.digest(of: article.text) == previous.textDigest {
            checked.etag = page.etag ?? previous.etag
            checked.lastModified = page.lastModified ?? previous.lastModified
            try checked.save(inItemDirectory: itemDirectory)
            return .unchanged
        }
        // Much shorter: a paywall's teaser, whose words the copy holds, keeps the copy; an
        // article the copy doesn't hold at all replaces it (a copy made from another page).
        guard Double(article.wordCount) >= Double(previous.wordCount) * Self.shortestUpdate
            || !Self.copyHolds(article.text, itemDirectory: itemDirectory)
        else {
            try checked.save(inItemDirectory: itemDirectory)
            return .kept
        }
        let copy = try await write(
            article, url: url, pageURL: page.finalURL, validators: PageValidators(etag: page.etag, lastModified: page.lastModified),
            fromSafari: false, header: header, previous: previous, highlights: highlights,
            incomplete: Self.looksIncomplete(article, comparedWith: page.text.flatMap(Self.pageText(of:)) ?? pageText),
            itemDirectory: itemDirectory, now: now
        )
        return .made(copy)
    }

    /// A page that can hold an article: found, a web page, not a sign-in.
    static func isPage(_ page: FetchedResource) -> Bool {
        page.statusCode < 400 && (page.mimeType.map { $0.contains("html") } ?? true) && page.text != nil
            && !PageText.isSignInPage(page.finalURL)
    }

    /// An article to read: long enough, not a consent, sign-in or block page.
    static func isArticle(_ article: ReaderArticle) -> Bool {
        article.isReadable && !PageText.isGate(title: article.heading) && !PageText.isBlockPage(title: article.heading)
    }

    /// A copy shorter than this share of the page's text probably missed part of the
    /// article (a paper copied as one of its sections). The page's text holds more than the
    /// article (captions, a list of references), hence the room.
    static let shortestCopy = 0.4
    /// Page text shorter than this says too little to judge a copy by.
    static let shortestReference = 1_500

    /// A page's readable text (its largest `<article>`, else its `<main>` or body, less
    /// menus, headers, footers and asides), to measure its copy against.
    /// Whether Safari's page is the item's own (at `url`): it doesn't name another site
    /// as its address ("og:url"), and every highlight the copy in place holds is in it.
    /// Safari may hand over the next page with the one before's link as the tab moves on;
    /// a copy made from it would lose the item's article and its highlights.
    static func isSamePage(
        _ html: String, article: ReaderArticle, url: URL, itemDirectory: URL, highlights: [String: TextQuote]
    ) -> Bool {
        if let named = ownAddress(in: html), let namedSite = site(of: named), let itemSite = site(of: url), namedSite != itemSite {
            return false
        }
        guard !highlights.isEmpty, let document = ReadingCopy.document(inItemDirectory: itemDirectory),
              let previous = (try? Data(contentsOf: document)).flatMap({ String(data: $0, encoding: .utf8) }),
              let previousText = ReadableText.extract(fromHTML: previous, maxCharacters: Self.comparedLetters)
        else { return true }
        let held = highlights.values.filter { HighlightRefinder.place($0, in: previousText) != .missing }
        guard !held.isEmpty else { return true }
        return held.allSatisfy { HighlightRefinder.place($0, in: article.text) != .missing }
    }

    /// Whether the copy in place holds most of these words: some stretches of them, the
    /// same letters whatever the spaces. Without a copy to read, it's taken to.
    static func copyHolds(_ text: String, itemDirectory: URL) -> Bool {
        guard let document = ReadingCopy.document(inItemDirectory: itemDirectory),
              let html = (try? Data(contentsOf: document)).flatMap({ String(data: $0, encoding: .utf8) }),
              let held = ReadableText.extract(fromHTML: html, maxCharacters: comparedLetters)
        else { return true }
        let letters = Array(text.lowercased().filter { !$0.isWhitespace })
        let copy = held.lowercased().filter { !$0.isWhitespace }
        guard letters.count >= 48 else { return true }
        let step = max(12, letters.count / 60)
        let pieces = stride(from: 0, to: letters.count - 11, by: step).prefix(60).map { String(letters[$0..<($0 + 12)]) }
        return pieces.filter { copy.contains($0) }.count * 10 >= pieces.count * 3
    }

    /// Text compared when telling whether a page is the copy's: all of a long article's.
    static let comparedLetters = 2_000_000

    /// The address a page gives itself in its "og:url" tag.
    static func ownAddress(in html: String) -> URL? {
        guard let tag = html.firstMatch(of: /(?i)<meta\b[^>]*["']og:url["'][^>]*>/)?.output,
              let content = String(tag).firstMatch(of: /(?i)\bcontent\s*=\s*["']([^"']+)["']/)?.output.1
        else { return nil }
        return URL(string: content.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "&amp;", with: "&"))
    }

    /// A site, whatever its "www." or "m.".
    static func site(of url: URL) -> String? {
        guard var host = url.host()?.lowercased(), !host.isEmpty else { return nil }
        for prefix in ["www.", "m.", "mobile."] where host.hasPrefix(prefix) { host.removeFirst(prefix.count) }
        return host
    }

    static func pageText(of html: String) -> String? {
        ReadableText.extract(fromHTML: html)
    }

    /// Whether `article` is much shorter than `pageText`, the page's readable text (as
    /// found when the article was saved, where the page isn't at hand).
    static func looksIncomplete(_ article: ReaderArticle, comparedWith pageText: String?) -> Bool {
        guard let pageText else { return false }
        let reference = ReaderHTML.weightedLength(of: pageText)
        guard reference >= shortestReference else { return false }
        return Double(ReaderHTML.weightedLength(of: article.text)) < Double(reference) * shortestCopy
    }

    /// A whole PDF: one the site gave in full (not cut at the most a document is fetched
    /// to), and a PDF by its first bytes, not a sign-in page in its place.
    static func isPDF(_ page: FetchedResource) -> Bool {
        page.statusCode < 400 && page.data.starts(with: Data("%PDF".utf8))
            && page.data.count < URLSessionPageFetcher.maxDocumentBytes
    }

    /// Keeps a PDF's link's PDF (`reader/document.pdf`) in place of any copy before it.
    private func writePDF(_ page: FetchedResource, url: URL, header: Header, itemDirectory: URL, now: Date) throws -> ReadingCopy {
        let fileManager = FileManager.default
        let staging = itemDirectory.appending(path: ".\(ReadingCopy.directoryName)-new", directoryHint: .isDirectory)
        try? fileManager.removeItem(at: staging)
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            try page.data.write(to: staging.appending(path: ReadingCopy.pdfName))
            let copy = ReadingCopy(
                sourceURL: url, madeAt: now, etag: page.etag, lastModified: page.lastModified,
                title: header.title, byline: header.byline, siteName: header.siteName ?? page.finalURL.host(),
                wordCount: 0, imageCount: 0, byteSize: Int64(page.data.count), checkedAt: now, isPDF: true
            )
            try copy.encoded().write(to: staging.appending(path: ReadingCopy.infoName))
            let destination = ReadingCopy.directory(inItemDirectory: itemDirectory)
            if fileManager.fileExists(atPath: destination.path(percentEncoded: false)) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: staging, to: destination)
            return copy
        } catch {
            try? fileManager.removeItem(at: staging)
            throw error
        }
    }

    /// Writes the article's copy, with its pictures, beside the copy before it, then puts
    /// it in that one's place.
    private func write(
        _ article: ReaderArticle, url: URL, pageURL: URL, validators: PageValidators, fromSafari: Bool, header: Header,
        previous: ReadingCopy?, highlights: [String: TextQuote], incomplete: Bool, pageDrawings: Int? = nil,
        itemDirectory: URL, now: Date
    ) async throws -> ReadingCopy {
        let fileManager = FileManager.default
        let staging = itemDirectory.appending(path: ".\(ReadingCopy.directoryName)-new", directoryHint: .isDirectory)
        try? fileManager.removeItem(at: staging)
        let imagesDirectory = staging.appending(path: ReadingCopy.imagesName, directoryHint: .isDirectory)
        try fileManager.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
        var kept: [Int: ReaderHTML.KeptImage] = [:]
        var byteSize: Int64 = 0
        do {
            let pictures = try await fetchPictures(Array(article.images.prefix(Self.maxImages)), shownOn: pageURL)
            for (index, result) in pictures.enumerated() {
                guard let picture = result.picture else { continue }
                guard byteSize + Int64(picture.data.count) <= Self.maxBytes / 10 * 9 else { break }
                let fileName = "\(index).\(picture.fileExtension)"
                try picture.data.write(to: imagesDirectory.appending(path: fileName))
                byteSize += Int64(picture.data.count)
                kept[index] = ReaderHTML.KeptImage(fileName: fileName, width: picture.width, height: picture.height)
            }
            #if DEBUG && canImport(os)
            // How many of the article's pictures the copy kept, and why the others weren't.
            let reasons = Dictionary(grouping: pictures.compactMap(\.failure), by: { $0 }).map { "\($0.key) ×\($0.value.count)" }.sorted()
            DebugTiming.event("reading copy pictures \(pageURL.host() ?? "-") found \(article.images.count) kept \(kept.count)"
                + (reasons.isEmpty ? "" : " not kept: " + reasons.joined(separator: ", ")))
            #endif
            let title = [header.title, article.heading, pageURL.host()].lazy.compactMap { $0 }
                .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }.first { !$0.isEmpty } ?? ""
            let document = Data(
                ReaderHTML.document(
                    for: article, title: title, byline: header.byline, siteName: header.siteName ?? pageURL.host(),
                    published: header.published, sourceURL: url, images: kept
                ).utf8
            )
            try document.write(to: staging.appending(path: ReadingCopy.documentName))
            byteSize += Int64(document.count)
            let digest = ReadingCopy.digest(of: article.text)
            // Updated: an earlier copy whose words were different. Its highlights are
            // found again in the new words (O6); a first copy's are as they were saved.
            let changed = previous?.textDigest.map { $0 != digest } ?? false
            let placements = previous == nil ? [:] : HighlightRefinder.placements(of: highlights, in: article.text)
            let copy = ReadingCopy(
                sourceURL: url, madeAt: now, etag: validators.etag, lastModified: validators.lastModified, title: title,
                byline: header.byline, siteName: header.siteName, wordCount: article.wordCount, imageCount: kept.count,
                byteSize: byteSize, fromSafari: fromSafari, checkedAt: now, updatedAt: changed ? now : previous?.updatedAt,
                textDigest: digest, placements: placements.isEmpty ? nil : placements, looksIncomplete: incomplete ? true : nil,
                drawingCount: fromSafari ? pageDrawings : nil
            )
            try copy.encoded().write(to: staging.appending(path: ReadingCopy.infoName))
            let destination = ReadingCopy.directory(inItemDirectory: itemDirectory)
            if fileManager.fileExists(atPath: destination.path(percentEncoded: false)) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: staging, to: destination)
            return copy
        } catch {
            try? fileManager.removeItem(at: staging)
            throw error
        }
    }

    /// A picture fetched for the copy: made smaller (or a drawing as it came), else why not.
    struct FetchedPicture: Sendable {
        var picture: ReaderPicture.Made?
        var failure: String?
    }

    /// The pictures at `urls`, of the article at `page`, made smaller, in their order;
    /// without a picture for one that couldn't be fetched or read. Throws only when cancelled.
    func fetchPictures(_ urls: [URL], shownOn page: URL) async throws -> [FetchedPicture] {
        var pictures = [FetchedPicture](repeating: FetchedPicture(), count: urls.count)
        var start = 0
        while start < urls.count {
            try Task.checkCancellation()
            let batch = start..<min(start + Self.parallelFetches, urls.count)
            let fetched = await withTaskGroup(of: (Int, FetchedPicture).self) { group -> [(Int, FetchedPicture)] in
                for index in batch {
                    let (url, fetcher) = (urls[index], fetcher)
                    group.addTask { (index, await Self.picture(at: url, shownOn: page, fetcher: fetcher)) }
                }
                var results: [(Int, FetchedPicture)] = []
                for await result in group { results.append(result) }
                return results
            }
            for (index, picture) in fetched { pictures[index] = picture }
            start = batch.upperBound
        }
        try Task.checkCancellation()
        return pictures
    }

    /// One picture: a photo or chart made smaller, or a drawing (SVG) kept as it came.
    static func picture(at url: URL, shownOn page: URL, fetcher: any PageFetcher) async -> FetchedPicture {
        // A chart the page drew, kept in Safari's page: read here, nothing fetched.
        if url.scheme?.lowercased() == "data" {
            guard let decoded = decodeDataAddress(url.absoluteString) else { return FetchedPicture(failure: "unreadable drawing") }
            return made(from: FetchedResource(data: decoded.data, mimeType: decoded.mimeType, finalURL: page))
        }
        guard let resource = try? await fetcher.fetchPicture(url, shownOn: page) else { return FetchedPicture(failure: "not fetched") }
        guard resource.statusCode < 400 else { return FetchedPicture(failure: "status \(resource.statusCode)") }
        return made(from: resource)
    }

    static func made(from resource: FetchedResource) -> FetchedPicture {
        if ReaderPicture.isDrawing(resource.data, mimeType: resource.mimeType) {
            let drawing = ReaderPicture.drawing(from: resource.data)
            return FetchedPicture(picture: drawing, failure: drawing == nil ? "drawing without a size, or an icon" : nil)
        }
        guard resource.mimeType.map({ $0.hasPrefix("image/") || $0.contains("octet-stream") }) ?? true else {
            return FetchedPicture(failure: "not a picture (\(resource.mimeType ?? "-"))")
        }
        let made = ReaderPicture.make(from: resource.data)
        return FetchedPicture(picture: made, failure: made == nil ? "unreadable" : nil)
    }

    /// A `data:` address's bytes and type: "data:image/svg+xml;charset=utf-8,%3Csvg…"
    /// or "data:image/png;base64,iVBOR…".
    static func decodeDataAddress(_ address: String) -> (data: Data, mimeType: String)? {
        guard address.hasPrefix("data:"), let comma = address.firstIndex(of: ",") else { return nil }
        let header = address[address.index(address.startIndex, offsetBy: 5)..<comma]
        let payload = String(address[address.index(after: comma)...])
        let parts = header.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        guard let mimeType = parts.first, mimeType.hasPrefix("image/") else { return nil }
        if parts.contains("base64") {
            guard let data = Data(base64Encoded: payload.removingPercentEncoding ?? payload, options: .ignoreUnknownCharacters) else { return nil }
            return (data, mimeType)
        }
        guard let text = payload.removingPercentEncoding else { return nil }
        return (Data(text.utf8), mimeType)
    }
}
