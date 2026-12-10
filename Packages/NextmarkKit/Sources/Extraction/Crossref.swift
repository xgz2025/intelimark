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
import Model

/// A paper by its DOI, from Crossref's public records (Docs/release_1.1.0.md §2.4): for the
/// publishers whose pages turn apps away (ACM's, Wiley's, ScienceDirect's) or draw them with
/// scripts (IEEE's). Only the DOI is sent, as a book scan sends only its ISBN.
public enum Crossref {
    /// The record's address: the DOI as it's written, its slashes kept.
    public static func url(forDOI doi: String) -> URL? {
        let bare = doi.trimmingCharacters(in: .whitespacesAndNewlines)
        guard bare.hasPrefix("10."), bare.count <= 300,
              let path = bare.addingPercentEncoding(withAllowedCharacters: allowed)
        else { return nil }
        return URL(string: "https://api.crossref.org/works/" + path)
    }

    /// A DOI's characters as a path may hold them: no "?", "#" or "%", which would end it.
    private static let allowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "?#%;"))

    /// The paper Crossref's record describes: its title, authors, journal, publisher, date,
    /// abstract and DOI. Nil when the record says nothing of these.
    public static func article(fromJSON data: Data) -> ArticleFields? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let work = root["message"] as? [String: Any]
        else { return nil }
        func first(_ key: String) -> String? {
            (work[key] as? [String])?.lazy.map(clean).first { !$0.isEmpty }
        }
        let authors = (work["author"] as? [[String: Any]] ?? []).prefix(60).compactMap { person -> String? in
            if let name = person["name"] as? String { return clean(name) }
            let given = (person["given"] as? String).map(clean)
            let family = (person["family"] as? String).map(clean)
            let parts = [given, family].compactMap { $0 }.filter { !$0.isEmpty }
            return parts.isEmpty ? nil : parts.joined(separator: " ")
        }
        let abstract = (work["abstract"] as? String).map { ArticleTags.cleanedAbstract(clean($0)) }.flatMap { $0.isEmpty ? nil : $0 }
        let article = ArticleFields(
            headline: first("title").map(MathText.unicode),
            author: authors.isEmpty ? nil : authors.joined(separator: ", "),
            publisher: (work["publisher"] as? String).map(clean).flatMap { $0.isEmpty ? nil : $0 },
            publishedAt: date(in: work),
            abstract: abstract.map { String($0.prefix(4000)) },
            venue: first("container-title") ?? first("short-container-title"),
            doi: (work["DOI"] as? String).map(clean).flatMap { $0.hasPrefix("10.") ? $0 : nil }
        )
        return article.headline == nil && article.author == nil && article.abstract == nil ? nil : article
    }

    /// Whether two titles name the same paper: most of the shorter one's words are in the
    /// other. A DOI found on a page or a first page may be one it cites; its record is used
    /// only when it's this paper's.
    public static func sameTitle(_ one: String?, _ other: String?) -> Bool {
        func words(_ text: String) -> [String] {
            text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 2 }
        }
        guard let one, let other else { return false }
        let (a, b) = (words(one), Set(words(other)))
        guard !a.isEmpty, !b.isEmpty else { return false }
        let (shorter, longer) = a.count <= b.count ? (a, b) : (Array(b), Set(a))
        return shorter.filter(longer.contains).count * 10 >= shorter.count * 7
    }

    /// When it appeared: in print, else online, else as Crossref records it issued.
    static func date(in work: [String: Any]) -> Date? {
        for key in ["published-print", "published-online", "published", "issued"] {
            guard let parts = (work[key] as? [String: Any])?["date-parts"] as? [[Any]], let first = parts.first,
                  let year = first.first.flatMap(number), (1000...3000).contains(year)
            else { continue }
            var components = DateComponents(calendar: Calendar(identifier: .gregorian), timeZone: TimeZone(identifier: "UTC"))
            components.year = year
            components.month = first.count > 1 ? first[1] as? Int ?? number(first[1]) : 1
            components.day = first.count > 2 ? first[2] as? Int ?? number(first[2]) : 1
            return components.date
        }
        return nil
    }

    private static func number(_ value: Any) -> Int? {
        (value as? Int) ?? (value as? NSNumber)?.intValue ?? (value as? String).flatMap { Int($0) }
    }

    /// Text without its JATS or HTML tags (`<jats:p>`, `<i>`), entities and runs of spaces.
    static func clean(_ text: String) -> String {
        var result = text.replacing(#/</?[A-Za-z][\w:.\-]*(?:\s[^<>]*)?/?>/#, with: " ")
        for (entity, character) in [
            ("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&amp;", "&"),
        ] {
            result = result.replacingOccurrences(of: entity, with: character)
        }
        return result.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
