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

/// A downloaded web resource, capped in size.
public struct FetchedResource: Sendable, Equatable {
    public var data: Data
    public var mimeType: String?
    public var textEncodingName: String?
    public var finalURL: URL
    public var statusCode: Int
    /// The response's `ETag` and `Last-Modified`, to ask later whether the page changed.
    public var etag: String?
    public var lastModified: String?

    public init(
        data: Data, mimeType: String?, textEncodingName: String? = nil, finalURL: URL, statusCode: Int = 200,
        etag: String? = nil, lastModified: String? = nil
    ) {
        self.data = data
        self.mimeType = mimeType
        self.textEncodingName = textEncodingName
        self.finalURL = finalURL
        self.statusCode = statusCode
        self.etag = etag
        self.lastModified = lastModified
    }

    public var text: String? {
        if let name = textEncodingName {
            let encoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
            if encoding != kCFStringEncodingInvalidId {
                let nsEncoding = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(encoding))
                if let text = String(data: data, encoding: nsEncoding) { return text }
            }
        }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
    }
}

public protocol PageFetcher: Sendable {
    func fetch(_ url: URL) async throws -> FetchedResource
    /// The page only if it changed since the copy made from it: else status 304, with
    /// nothing in it. Fetchers that can't ask fetch it whole.
    func fetch(_ url: URL, changedSince validators: PageValidators) async throws -> FetchedResource
    /// A page for its reading copy: as `fetch(_:changedSince:)`, but allowed to be longer
    /// (a paper's page, with its formulas, can be several megabytes).
    func fetchArticle(_ url: URL, changedSince validators: PageValidators) async throws -> FetchedResource
    /// A picture of the article at `page`, asked for as a browser showing that page asks:
    /// for a picture, from that site. Fetchers that can't, fetch it as any address.
    func fetchPicture(_ url: URL, shownOn page: URL) async throws -> FetchedResource
}

extension PageFetcher {
    public func fetchPicture(_ url: URL, shownOn page: URL) async throws -> FetchedResource {
        try await fetch(url)
    }

    public func fetch(_ url: URL, changedSince validators: PageValidators) async throws -> FetchedResource {
        try await fetch(url)
    }

    public func fetchArticle(_ url: URL, changedSince validators: PageValidators) async throws -> FetchedResource {
        try await fetch(url, changedSince: validators)
    }
}

/// What a site said of a page last time (`ETag`, `Last-Modified`), to ask whether it changed.
public struct PageValidators: Sendable, Equatable {
    public var etag: String?
    public var lastModified: String?

    public init(etag: String? = nil, lastModified: String? = nil) {
        self.etag = etag
        self.lastModified = lastModified
    }

    public var isEmpty: Bool { etag == nil && lastModified == nil }
}

/// Fetches the saved URL directly — the only page Laterwise ever requests — and the
/// pictures of a saved article's reading copy (Docs/architecture.md §12). Ephemeral
/// session: no cookies, no cache.
public struct URLSessionPageFetcher: PageFetcher {
    static let maxHTMLBytes = 3_000_000
    /// A page read for its reading copy.
    static let maxArticleBytes = 10_000_000
    public static let maxDocumentBytes = 25_000_000

    private let session: URLSession

    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 60
        configuration.httpAdditionalHeaders = [
            "Accept": "text/html,application/xhtml+xml,application/pdf;q=0.9,image/*;q=0.8,*/*;q=0.5",
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15 Laterwise/1.0",
        ]
        session = URLSession(configuration: configuration)
    }

    /// A page cut off at the size limit can end inside a multi-byte character, which
    /// makes the whole page fail UTF-8 decoding and come out garbled.
    static func dropIncompleteUTF8Tail(_ data: inout Data) {
        // Walk back over continuation bytes (10xxxxxx) to the last character's first byte.
        var index = data.endIndex
        var continuation = 0
        while index > data.startIndex, continuation < 3, data[index - 1] & 0b1100_0000 == 0b1000_0000 {
            index -= 1
            continuation += 1
        }
        guard index > data.startIndex else { return }
        let lead = data[index - 1]
        guard lead >= 0b1100_0000 else { return }
        let length = lead >= 0b1111_0000 ? 4 : lead >= 0b1110_0000 ? 3 : 2
        if continuation + 1 < length {
            data.removeSubrange((index - 1)...)
        }
    }

    public func fetch(_ url: URL) async throws -> FetchedResource {
        try await fetch(url, changedSince: PageValidators())
    }

    public func fetch(_ url: URL, changedSince validators: PageValidators) async throws -> FetchedResource {
        try await fetch(url, changedSince: validators, htmlLimit: Self.maxHTMLBytes)
    }

    public func fetchArticle(_ url: URL, changedSince validators: PageValidators) async throws -> FetchedResource {
        try await fetch(url, changedSince: validators, htmlLimit: Self.maxArticleBytes)
    }

    /// The `Accept` a browser sends for a picture.
    static let pictureAccept = "image/avif,image/webp,image/apng,image/svg+xml,image/*;q=0.8,*/*;q=0.5"

    /// Asked for as Safari asks for a page's picture: for a picture, from the page's site
    /// (its origin alone, as Safari tells another site; nothing more of the page), since
    /// many sites refuse their pictures to requests from nowhere. A site that's busy
    /// (429, 503) is asked once more, a moment later.
    public func fetchPicture(_ url: URL, shownOn page: URL) async throws -> FetchedResource {
        var headers = ["Accept": Self.pictureAccept]
        if let scheme = page.scheme?.lowercased(), ["http", "https"].contains(scheme), let host = page.host() {
            headers["Referer"] = "\(scheme)://\(host)\(page.port.map { ":\($0)" } ?? "")/"
        }
        let first = try await fetch(url, changedSince: PageValidators(), htmlLimit: Self.maxHTMLBytes, headers: headers)
        guard first.statusCode == 429 || first.statusCode == 503 else { return first }
        try await Task.sleep(for: .seconds(1.5))
        return try await fetch(url, changedSince: PageValidators(), htmlLimit: Self.maxHTMLBytes, headers: headers)
    }

    private func fetch(
        _ url: URL, changedSince validators: PageValidators, htmlLimit: Int, headers: [String: String] = [:]
    ) async throws -> FetchedResource {
        // App Transport Security allows only https; sites shared as http:// (Xiaohongshu's
        // links) serve it too.
        var url = url
        if url.scheme == "http", var components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            components.scheme = "https"
            url = components.url ?? url
        }
        var request = URLRequest(url: url)
        for (field, value) in headers { request.setValue(value, forHTTPHeaderField: field) }
        if let etag = validators.etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        if let lastModified = validators.lastModified { request.setValue(lastModified, forHTTPHeaderField: "If-Modified-Since") }
        let (bytes, response) = try await session.bytes(for: request)
        let http = response as? HTTPURLResponse
        let mimeType = response.mimeType?.lowercased()
        // A ticket's or a paper's PDF is often served as any file ("binary/octet-stream"):
        // by its name, it's a document, not a page to cut short.
        let isDocument = mimeType?.contains("pdf") == true || mimeType?.hasPrefix("image/") == true
            || url.path().lowercased().hasSuffix(".pdf")
        let limit = isDocument ? Self.maxDocumentBytes : htmlLimit

        var data = Data()
        if response.expectedContentLength > 0 {
            data.reserveCapacity(min(Int(response.expectedContentLength), limit))
        }
        for try await byte in bytes {
            data.append(byte)
            if data.count >= limit { break }
        }
        if !isDocument, data.count >= limit {
            Self.dropIncompleteUTF8Tail(&data)
        }
        return FetchedResource(
            data: data,
            mimeType: mimeType,
            textEncodingName: response.textEncodingName,
            finalURL: response.url ?? url,
            statusCode: http?.statusCode ?? 200,
            etag: http?.value(forHTTPHeaderField: "ETag"),
            lastModified: http?.value(forHTTPHeaderField: "Last-Modified")
        )
    }
}
