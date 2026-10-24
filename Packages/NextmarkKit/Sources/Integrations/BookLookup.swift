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

/// Looks a book up by its ISBN, when the person scans its barcode: Open Library first,
/// then Google Books, which knows more books in Chinese. Only the number is sent, and
/// only then; nothing else Laterwise has goes with it.
public enum BookLookup {
    public static func lookUp(isbn: String, session: URLSession = .shared) async -> BookInfo? {
        if let url = URL(string: "https://openlibrary.org/api/books?bibkeys=ISBN:\(isbn)&format=json&jscmd=data"),
           let data = await fetch(url, session: session), let book = openLibrary(data, isbn: isbn) {
            return book
        }
        if let url = URL(string: "https://www.googleapis.com/books/v1/volumes?q=isbn:\(isbn)"),
           let data = await fetch(url, session: session), let book = googleBooks(data) {
            return book
        }
        return nil
    }

    private static func fetch(_ url: URL, session: URLSession) async -> Data? {
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) == true
        else { return nil }
        return data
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
