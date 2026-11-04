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

/// A book as its ISBN names it: its title, authors and publisher.
public struct BookInfo: Sendable, Equatable {
    public var title: String
    public var subtitle: String?
    public var authors: [String]
    public var publisher: String?
    public var year: String?

    public init(title: String, subtitle: String? = nil, authors: [String] = [], publisher: String? = nil, year: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.authors = authors
        self.publisher = publisher
        self.year = year
    }

    /// "Daniel Kahneman · Farrar, Straus and Giroux, 2011".
    public var byline: String? {
        let made = [publisher, year].compactMap { $0 }.joined(separator: ", ")
        let parts = [authors.isEmpty ? nil : authors.joined(separator: ", "), made.isEmpty ? nil : made].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Looks a book up by its ISBN, when the person scans its barcode. Only the number is
/// sent, and only then; nothing else Laterwise has goes with it. Several places know
/// books, each some better than others and not all reachable everywhere: Douban knows
/// almost every book published in China (978-7…) and is reachable there, where Google
/// Books isn't; Open Library and Google Books know most others; Apple Books knows its
/// own e-books. Each is given a few seconds, so one that can't be reached doesn't hold
/// up the next.
public enum BookLookup {
    enum Source: CaseIterable {
        case douban, openLibrary, googleBooks, appleBooks
    }

    /// The places to ask, the likeliest to know the book first.
    static func sources(for isbn: String) -> [Source] {
        isbn.hasPrefix("9787") ? [.douban, .openLibrary, .googleBooks, .appleBooks] : [.openLibrary, .googleBooks, .douban, .appleBooks]
    }

    public static func lookUp(isbn: String, session: URLSession = .shared) async -> BookInfo? {
        for source in sources(for: isbn) {
            if let book = await lookUp(isbn: isbn, in: source, session: session) { return book }
        }
        return nil
    }

    static func lookUp(isbn: String, in source: Source, session: URLSession) async -> BookInfo? {
        switch source {
        case .douban:
            // Its book page, which the ISBN's address leads to; read as a browser would.
            guard let url = URL(string: "https://book.douban.com/isbn/\(isbn)/"),
                  let data = await fetch(url, accept: "text/html", session: session)
            else { return nil }
            return douban(String(decoding: data, as: UTF8.self))
        case .openLibrary:
            guard let url = URL(string: "https://openlibrary.org/api/books?bibkeys=ISBN:\(isbn)&format=json&jscmd=data"),
                  let data = await fetch(url, session: session)
            else { return nil }
            return openLibrary(data, isbn: isbn)
        case .googleBooks:
            guard let url = URL(string: "https://www.googleapis.com/books/v1/volumes?q=isbn:\(isbn)"),
                  let data = await fetch(url, session: session)
            else { return nil }
            return googleBooks(data)
        case .appleBooks:
            let country = Locale.current.region?.identifier.lowercased() ?? "us"
            guard let url = URL(string: "https://itunes.apple.com/lookup?isbn=\(isbn)&country=\(country)"),
                  let data = await fetch(url, session: session)
            else { return nil }
            return appleBooks(data)
        }
    }

    private static func fetch(_ url: URL, accept: String = "application/json", session: URLSession) async -> Data? {
        var request = URLRequest(url: url, timeoutInterval: 6)
        request.setValue(accept, forHTTPHeaderField: "Accept")
        if accept == "text/html" {
            // A page for people: it answers a browser.
            request.setValue(
                "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1",
                forHTTPHeaderField: "User-Agent"
            )
            request.setValue(Locale.preferredLanguages.prefix(3).joined(separator: ","), forHTTPHeaderField: "Accept-Language")
        }
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) == true
        else { return nil }
        return data
    }

    /// Douban's book page: its title (`og:title`), its authors (`book:author`), and the
    /// publisher, subtitle and year in its info box ("出版社: 人民邮电出版社").
    static func douban(_ html: String) -> BookInfo? {
        func meta(_ property: String) -> [String] {
            html.matches(of: #/<meta\s+property="([^"]+)"\s+content="([^"]*)"/#)
                .filter { $0.output.1 == property }
                .compactMap { text(decoded(String($0.output.2))) }
        }
        func info(_ label: String) -> String? {
            guard let range = html.range(of: "\(label):</span>") else { return nil }
            var rest = String(html[range.upperBound...].prefix(400))
            // The value, or the link that is its value, up to the field's end.
            if let end = rest.range(of: "<br") { rest = String(rest[..<end.lowerBound]) }
            let plain = rest.replacing(#/<[^>]+>/#, with: "")
            return plain.split(whereSeparator: \.isNewline).lazy.compactMap { text(decoded(String($0))) }.first
        }
        guard let title = meta("og:title").first ?? html.firstMatch(of: #/<span property="v:itemreviewed">([^<]+)</span>/#).flatMap({ text(decoded(String($0.output.1))) })
        else { return nil }
        return BookInfo(
            title: title, subtitle: info("副标题"), authors: meta("book:author"),
            publisher: info("出版社"), year: info("出版年").flatMap(year)
        )
    }

    /// Apple Books' answer: `{"resultCount": 1, "results": [{"trackName", "artistName", "releaseDate"}]}`.
    static func appleBooks(_ data: Data) -> BookInfo? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = (root["results"] as? [[String: Any]])?.first, let title = text(result["trackName"])
        else { return nil }
        return BookInfo(
            title: title, authors: text(result["artistName"]).map { [$0] } ?? [],
            year: text(result["releaseDate"]).flatMap(year)
        )
    }

    /// "&amp;" and its like, as a page's HTML writes them.
    static func decoded(_ html: String) -> String {
        var text = html
        for (entity, character) in [("&quot;", "\""), ("&#39;", "'"), ("&#x27;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " "), ("&amp;", "&")] {
            text = text.replacingOccurrences(of: entity, with: character)
        }
        return text
    }

    /// Open Library's `jscmd=data` answer: `{"ISBN:978…": {"title", "authors": [{"name"}], …}}`.
    static func openLibrary(_ data: Data, isbn: String) -> BookInfo? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let book = root["ISBN:\(isbn)"] as? [String: Any], let title = text(book["title"])
        else { return nil }
        let names = { (key: String) -> [String] in
            (book[key] as? [[String: Any]] ?? []).compactMap { text($0["name"]) }
        }
        return BookInfo(
            title: title, subtitle: text(book["subtitle"]), authors: names("authors"),
            publisher: names("publishers").first, year: text(book["publish_date"]).flatMap(year)
        )
    }

    /// Google Books' answer: `{"items": [{"volumeInfo": {"title", "authors", "publisher", "publishedDate"}}]}`.
    static func googleBooks(_ data: Data) -> BookInfo? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = root["items"] as? [[String: Any]], let info = items.first?["volumeInfo"] as? [String: Any],
              let title = text(info["title"])
        else { return nil }
        return BookInfo(
            title: title, subtitle: text(info["subtitle"]), authors: (info["authors"] as? [String] ?? []).compactMap { text($0) },
            publisher: text(info["publisher"]), year: text(info["publishedDate"]).flatMap(year)
        )
    }

    private static func text(_ value: Any?) -> String? {
        guard let value = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    /// The year in "October 25, 2011", "2011-10-25" or "2011".
    private static func year(_ date: String) -> String? {
        date.firstMatch(of: #/(1[5-9]|20)\d{2}/#).map { String($0.output.0) }
    }
}
