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

    /// Makes the copy of the page at `url` in `itemDirectory/reader/`, in place of any
    /// before it. Returns it, or nil where the page isn't an article to read (a sign-in,
    /// a list of links, a page that's gone). Throws where it couldn't be read now.
    public func make(url: URL, itemDirectory: URL, header: Header = Header(), now: Date = Date()) async throws -> ReadingCopy? {
        let fileManager = FileManager.default
        let sourcePage = itemDirectory.appending(path: ReadingCopy.sourcePageName)
        var pageURL = url
        var etag: String?
        var lastModified: String?
        var fromSafari = false
        let safariPage = (try? Data(contentsOf: sourcePage)).flatMap { String(data: $0, encoding: .utf8) }
        if safariPage != nil { fromSafari = true }
        // Safari's page is kept until it's made into a copy or found not to be an
        // article; not when the copy couldn't be finished now, to try it again.
        var settled = false
        defer { if settled, safariPage != nil { try? fileManager.removeItem(at: sourcePage) } }
        var article = safariPage.flatMap { ReaderHTML.article(fromHTML: $0, baseURL: url) }
        if article?.isReadable != true {
            let page = try await fetcher.fetch(url)
            if page.statusCode == 429 || page.statusCode >= 500 { throw TemporaryFailure(statusCode: page.statusCode) }
            guard page.statusCode < 400, page.mimeType.map({ $0.contains("html") }) ?? true, let text = page.text,
                  !PageText.isSignInPage(page.finalURL)
            else {
                settled = true
                return nil
            }
            pageURL = page.finalURL
            etag = page.etag
            lastModified = page.lastModified
            fromSafari = false
            article = ReaderHTML.article(fromHTML: text, baseURL: page.finalURL)
        }
        guard let article, article.isReadable, !PageText.isGate(title: article.heading), !PageText.isBlockPage(title: article.heading)
        else {
            settled = true
            return nil
        }

        // Made beside the copy before it, then put in its place.
        let staging = itemDirectory.appending(path: ".\(ReadingCopy.directoryName)-new", directoryHint: .isDirectory)
        try? fileManager.removeItem(at: staging)
        let imagesDirectory = staging.appending(path: ReadingCopy.imagesName, directoryHint: .isDirectory)
        try fileManager.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
        var kept: [Int: ReaderHTML.KeptImage] = [:]
        var byteSize: Int64 = 0
        do {
            let pictures = try await fetchPictures(Array(article.images.prefix(Self.maxImages)))
            for (index, picture) in pictures.enumerated() {
                guard let picture else { continue }
                guard byteSize + Int64(picture.data.count) <= Self.maxBytes / 10 * 9 else { break }
                let fileName = "\(index).\(picture.fileExtension)"
                try picture.data.write(to: imagesDirectory.appending(path: fileName))
                byteSize += Int64(picture.data.count)
                kept[index] = ReaderHTML.KeptImage(fileName: fileName, width: picture.width, height: picture.height)
            }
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
            let copy = ReadingCopy(
                sourceURL: url, madeAt: now, etag: etag, lastModified: lastModified, title: title, byline: header.byline,
                siteName: header.siteName, wordCount: article.wordCount, imageCount: kept.count, byteSize: byteSize,
                fromSafari: fromSafari
            )
            try copy.encoded().write(to: staging.appending(path: ReadingCopy.infoName))
            let destination = ReadingCopy.directory(inItemDirectory: itemDirectory)
            if fileManager.fileExists(atPath: destination.path(percentEncoded: false)) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: staging, to: destination)
            settled = true
            return copy
        } catch {
            try? fileManager.removeItem(at: staging)
            throw error
        }
    }

    /// The pictures at `urls`, made smaller, in their order; nil for one that couldn't
    /// be fetched or read. Throws only when cancelled.
    func fetchPictures(_ urls: [URL]) async throws -> [ReaderPicture.Made?] {
        var pictures = [ReaderPicture.Made?](repeating: nil, count: urls.count)
        var start = 0
        while start < urls.count {
            try Task.checkCancellation()
            let batch = start..<min(start + Self.parallelFetches, urls.count)
            let fetched = await withTaskGroup(of: (Int, ReaderPicture.Made?).self) { group -> [(Int, ReaderPicture.Made?)] in
                for index in batch {
                    let (url, fetcher) = (urls[index], fetcher)
                    group.addTask {
                        guard let resource = try? await fetcher.fetch(url), resource.statusCode < 400,
                              resource.mimeType.map({ $0.hasPrefix("image/") && !$0.contains("svg") }) ?? true
                        else { return (index, nil) }
                        return (index, ReaderPicture.make(from: resource.data))
                    }
                }
                var results: [(Int, ReaderPicture.Made?)] = []
                for await result in group { results.append(result) }
                return results
            }
            for (index, picture) in fetched { pictures[index] = picture }
            start = batch.upperBound
        }
        try Task.checkCancellation()
        return pictures
    }
}
