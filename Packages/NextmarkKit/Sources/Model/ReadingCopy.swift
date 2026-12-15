//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import CryptoKit
import Foundation

/// A saved article kept to read with no connection (Docs/release_1.1.0.md §5.13): the
/// article alone, as clean HTML with its pictures made smaller, in the item's folder.
///
///     Items/<id>/reader/index.html   the copy
///     Items/<id>/reader/images/…     its pictures (0.jpg, 1.png, …)
///     Items/<id>/reader/copy.json    where and when it was made (`ReadingCopy`)
///
/// A PDF's link keeps the PDF itself instead, to read in the PDF viewer offline:
///
///     Items/<id>/reader/document.pdf the PDF, as the site gave it
///     Items/<id>/reader/copy.json    its details (`isPDF`)
public struct ReadingCopy: Codable, Sendable, Equatable {
    public static let directoryName = "reader"
    public static let documentName = "index.html"
    public static let infoName = "copy.json"
    public static let imagesName = "images"
    /// A PDF's link: the PDF, kept to read offline.
    public static let pdfName = "document.pdf"
    /// The PDF as Extract fetched it, in the item's folder, until the reading-copy stage
    /// keeps it: the PDF is downloaded once, not again for its copy.
    public static let fetchedPDFName = "fetched.pdf"
    /// The page as Safari showed it (signed in, past a consent banner), kept by a save
    /// from Safari until its copy is made.
    public static let sourcePageName = "page.html"
    /// The copy's attachment record: `<directoryName>/<documentName>`.
    public static let attachmentFileName = "\(directoryName)/\(documentName)"

    /// How copies are made: a copy made by an earlier way is made again (2: a paper whole,
    /// with its formulas; 3: a story in parts whole, Medium's).
    public static let currentVersion = 3

    public var version: Int
    /// The page it was made from.
    public var sourceURL: URL
    public var madeAt: Date
    /// The page's `ETag` and `Last-Modified`, to ask the site whether it changed.
    public var etag: String?
    public var lastModified: String?
    public var title: String?
    public var byline: String?
    public var siteName: String?
    public var wordCount: Int
    public var imageCount: Int
    /// The copy's size on disk, its pictures included.
    public var byteSize: Int64
    /// Made from the page Safari showed, not fetched.
    public var fromSafari: Bool
    /// When the site was last asked whether the page changed (O5).
    public var checkedAt: Date?
    /// When this copy took the place of an earlier one whose article was different.
    public var updatedAt: Date?
    /// A digest of the article's words, to tell whether it changed.
    public var textDigest: String?
    /// Highlights (by ID) not where they were when the copy was updated (O6).
    public var placements: [String: HighlightPlacement]?
    /// Much shorter than the page's text found when the article was saved: the copy
    /// probably missed part of it, so the article opens in Safari while it's made again.
    public var looksIncomplete: Bool?
    /// The PDF a link leads to, kept as it is (`pdfName`), not an article made into HTML.
    public var isPDF: Bool?
    /// Figures Safari's page had drawn (charts as pictures, `drawnMarker`) when the copy was
    /// made from it: a page sent later with more of them drawn takes its place.
    public var drawingCount: Int?

    /// How the Safari extension and the share sheet mark a figure the page drew itself.
    public static let drawnMarker = "data-laterwise-drawing"

    /// How many figures a page Safari sent had drawn.
    public static func drawingCount(inPage html: String) -> Int {
        html.components(separatedBy: drawnMarker).count - 1
    }

    public init(
        version: Int = ReadingCopy.currentVersion, sourceURL: URL, madeAt: Date, etag: String? = nil,
        lastModified: String? = nil, title: String? = nil, byline: String? = nil, siteName: String? = nil,
        wordCount: Int, imageCount: Int, byteSize: Int64, fromSafari: Bool = false, checkedAt: Date? = nil,
        updatedAt: Date? = nil, textDigest: String? = nil, placements: [String: HighlightPlacement]? = nil,
        looksIncomplete: Bool? = nil, isPDF: Bool? = nil, drawingCount: Int? = nil
    ) {
        self.version = version
        self.sourceURL = sourceURL
        self.madeAt = madeAt
        self.etag = etag
        self.lastModified = lastModified
        self.title = title
        self.byline = byline
        self.siteName = siteName
        self.wordCount = wordCount
        self.imageCount = imageCount
        self.byteSize = byteSize
        self.fromSafari = fromSafari
        self.checkedAt = checkedAt
        self.updatedAt = updatedAt
        self.textDigest = textDigest
        self.placements = placements
        self.looksIncomplete = looksIncomplete
        self.isPDF = isPDF
        self.drawingCount = drawingCount
    }

    /// Whether the copy is one to read in place of the page: made the current way, and not
    /// much shorter than the page.
    public var isComplete: Bool {
        version >= Self.currentVersion && looksIncomplete != true
    }

    /// The copy's packed form, beside its folder, kept in iCloud (Pro, with Sync Original
    /// Files on; O7): the copy as one compressed file (`ReadingCopyPack`).
    public static let packName = "reader.pack"

    /// A digest of an article's words, whatever its spaces.
    public static func digest(of text: String) -> String {
        let words = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return SHA256.hash(data: Data(words.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// How many of the item's highlights are no longer on the page, of `ids`.
    public func missingHighlights(among ids: some Sequence<String>) -> Int {
        guard let placements else { return 0 }
        return ids.filter { placements[$0]?.state == .missing }.count
    }

    /// Writes what's known of the copy into its folder.
    public func save(inItemDirectory itemDirectory: URL) throws {
        try encoded().write(to: Self.directory(inItemDirectory: itemDirectory).appending(path: Self.infoName), options: .atomic)
    }

    /// The copy's folder in an item's folder.
    public static func directory(inItemDirectory itemDirectory: URL) -> URL {
        itemDirectory.appending(path: directoryName, directoryHint: .isDirectory)
    }

    /// The copy's page, where one has been made on this device.
    public static func document(inItemDirectory itemDirectory: URL) -> URL? {
        let url = directory(inItemDirectory: itemDirectory).appending(path: documentName)
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) ? url : nil
    }

    /// The PDF kept of a PDF's link, where it's on this device.
    public static func pdf(inItemDirectory itemDirectory: URL) -> URL? {
        let url = directory(inItemDirectory: itemDirectory).appending(path: pdfName)
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) ? url : nil
    }

    /// Marks an item whose copy was deleted in Settings › Offline Copies: it isn't made
    /// again by itself, only by Make Offline Copy (or a new save from Safari).
    public static let removedMarkerName = ".reader-removed"

    /// Whether the item's copy was deleted by hand, and not made again since.
    public static func wasRemoved(inItemDirectory itemDirectory: URL) -> Bool {
        FileManager.default.fileExists(atPath: itemDirectory.appending(path: removedMarkerName).path(percentEncoded: false))
    }

    /// Whether the item has something kept to read offline: its copy, or its PDF.
    public static func isKept(inItemDirectory itemDirectory: URL) -> Bool {
        document(inItemDirectory: itemDirectory) != nil || pdf(inItemDirectory: itemDirectory) != nil
    }

    /// What's known of the copy in an item's folder.
    public static func load(fromItemDirectory itemDirectory: URL) -> ReadingCopy? {
        load(fromDirectory: directory(inItemDirectory: itemDirectory))
    }

    /// What's known of the copy in its own folder.
    static func load(fromDirectory directory: URL) -> ReadingCopy? {
        guard let data = try? Data(contentsOf: directory.appending(path: infoName)) else { return nil }
        return try? decoder.decode(ReadingCopy.self, from: data)
    }

    /// The most a pack may unpack to: a copy's limit, with room for its page.
    public static let maxPackedBytes = 20_000_000

    public func encoded() throws -> Data {
        try Self.encoder.encode(self)
    }

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    /// Sites whose pages aren't articles to read: videos, maps, posts in an app's feed.
    /// Their items open as they always have.
    static let excludedHosts: Set<String> = [
        "youtube.com", "youtu.be", "vimeo.com", "tiktok.com", "douyin.com", "bilibili.com", "b23.tv", "twitch.tv",
        "instagram.com", "facebook.com", "x.com", "twitter.com", "threads.net", "xiaohongshu.com", "xhslink.com",
        "maps.google.com", "maps.apple.com", "maps.app.goo.gl", "goo.gl", "amap.com", "map.baidu.com", "spotify.com",
        "music.apple.com", "podcasts.apple.com", "apps.apple.com", "open.spotify.com", "drive.google.com",
        "docs.google.com", "dropbox.com", "figma.com",
    ]

    /// Whether a page at `url` can be kept as a reading copy: a web page, not a PDF or a
    /// picture, on a site of articles.
    public static func canKeep(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              var host = url.host()?.lowercased()
        else { return false }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        if host.hasPrefix("m.") { host.removeFirst(2) }
        if excludedHosts.contains(host) || excludedHosts.contains(where: { host.hasSuffix("." + $0) }) { return false }
        // Google's maps live at google.com/maps.
        if host.hasPrefix("google."), url.path().hasPrefix("/maps") { return false }
        let fileExtension = url.pathExtension.lowercased()
        return !["pdf", "jpg", "jpeg", "png", "gif", "webp", "heic", "svg", "mp4", "mov", "mp3", "m4a", "zip", "epub", "doc", "docx", "ppt", "pptx", "xls", "xlsx"].contains(fileExtension)
    }
}
