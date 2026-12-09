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

/// A paper or a story, from the tags its page carries for search engines: Google
/// Scholar's `citation_*` (arXiv, ResearchGate, journals, bioRxiv, ACM, IEEE, Nature),
/// Dublin Core's `dc.*`, PRISM's `prism.*`, and Open Graph's `article:*` and `author`
/// (news sites, blogs, Medium).
public enum ArticleTags {
    static let keys: Set<String> = [
        "citation_title", "citation_author", "citation_authors", "citation_date", "citation_publication_date",
        "citation_online_date", "citation_journal_title", "citation_conference_title", "citation_inbook_title",
        "citation_publisher", "citation_doi", "citation_abstract", "citation_arxiv_id", "citation_pdf_url",
        "dc.title", "dc.creator", "dc.date", "dc.publisher", "dc.identifier", "dc.description",
        "dcterms.title", "dcterms.creator", "dcterms.date", "dcterms.issued", "dcterms.abstract",
        "prism.publicationname", "prism.doi", "prism.publicationdate",
        "article:published_time", "article:author", "og:article:author", "author", "og:type", "parsely-author", "parsely-pub-date",
        "sailthru.author", "sailthru.date", "publish-date", "pubdate", "date",
    ]

    static func isArticleKey(_ key: String) -> Bool { keys.contains(key) }

    /// The paper's or story's fields, when the tags name it as one: a scholarly title, or
    /// a story's author or date. Nil for a page that's neither (a shop, a home page).
    public static func article(from tags: [String: [String]], description: String?, siteName: String?) -> ArticleFields? {
        func first(_ names: String...) -> String? {
            for name in names {
                if let value = tags[name]?.first?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty { return value }
            }
            return nil
        }
        let scholarly = first("citation_title", "dc.title", "dcterms.title") != nil
            && (tags["citation_author"] != nil || tags["dc.creator"] != nil || first("citation_doi", "citation_journal_title") != nil)
        let story = first("og:type")?.lowercased() == "article"
        let authors = authorNames(tags)
        let date = first(
            "citation_publication_date", "citation_date", "citation_online_date", "prism.publicationdate", "dc.date",
            "dcterms.issued", "dcterms.date", "article:published_time", "parsely-pub-date", "sailthru.date", "publish-date", "pubdate"
        ).flatMap(date(from:))
        guard scholarly || (story && (!authors.isEmpty || date != nil)) || (!authors.isEmpty && date != nil) else { return nil }

        var venue = first("citation_journal_title", "citation_conference_title", "citation_inbook_title", "prism.publicationname")
        if venue == nil, first("citation_arxiv_id") != nil || (siteName ?? "").lowercased() == "arxiv.org" { venue = "arXiv" }
        let abstract = first("citation_abstract", "dcterms.abstract", "dc.description").map(cleanedAbstract)
            ?? (scholarly ? description.map(cleanedAbstract) : nil)
        return ArticleFields(
            // Its math as the page draws it: "𝒪(n²)", not "$\mathcal{O}(n^2)$".
            headline: first("citation_title", "dc.title", "dcterms.title").map(MathText.unicode),
            author: authors.isEmpty ? nil : authors.joined(separator: ", "),
            publisher: first("citation_publisher", "dc.publisher") ?? siteName,
            publishedAt: date,
            abstract: scholarly ? abstract : nil,
            venue: venue,
            doi: first("citation_doi", "prism.doi").flatMap(doi(from:))
                ?? tags["dc.identifier"]?.lazy.compactMap(doi(from:)).first
        )
    }

    /// Every author, each once, as a person writes their name: Scholar's "Lee, Ann" is
    /// "Ann Lee". A profile link (`article:author` is often one) isn't a name.
    static func authorNames(_ tags: [String: [String]]) -> [String] {
        var values = tags["citation_author"] ?? tags["dc.creator"] ?? tags["dcterms.creator"] ?? []
        if values.isEmpty, let joined = tags["citation_authors"]?.first {
            values = joined.split(separator: ";").map(String.init)
        }
        if values.isEmpty {
            // WeChat's articles name their account in og:article:author.
            values = tags["author"] ?? tags["article:author"] ?? tags["og:article:author"] ?? tags["parsely-author"]
                ?? tags["sailthru.author"] ?? []
        }
        var names: [String] = []
        for value in values {
            var name = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !name.contains("://"), !name.hasPrefix("@"), name.count <= 80 else { continue }
            let parts = name.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2, !parts[0].contains(" ") || !parts[1].contains(" ") {
                name = parts[1] + " " + parts[0]
            }
            if !names.contains(name) { names.append(name) }
        }
        return names
    }

    /// "2026/02/11", "2026-02-11", "2026-02", "2026", or a full ISO date and time.
    static func date(from text: String) -> Date? {
        if let parsed = SchemaDate.parse(text) { return parsed }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        for format in ["yyyy/MM/dd", "yyyy/M/d", "yyyy-MM", "yyyy/MM", "yyyy", "MMMM d, yyyy", "d MMMM yyyy"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text.trimmingCharacters(in: .whitespaces)) { return date }
        }
        return nil
    }

    /// A DOI alone: "doi:10.1/x" and "https://doi.org/10.1/x" are "10.1/x".
    static func doi(from text: String) -> String? {
        guard let match = text.firstMatch(of: #/10\.\d{4,9}/[^\s"<>]+/#) else { return nil }
        return String(match.output).trimmingCharacters(in: CharacterSet(charactersIn: ".,;"))
    }

    /// An abstract without its label ("Abstract: …") and with its lines joined.
    static func cleanedAbstract(_ text: String) -> String {
        var cleaned = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        for label in ["Abstract:", "Abstract.", "Abstract", "ABSTRACT"] where cleaned.hasPrefix(label) {
            cleaned = String(cleaned.dropFirst(label.count)).trimmingCharacters(in: .whitespaces)
            break
        }
        return String(MathText.unicode(cleaned).prefix(4000))
    }
}

/// A paper's own page for the PDF of it: its abstract, authors and journal are there,
/// not in the file (arXiv, OpenReview, bioRxiv, medRxiv, the ACL Anthology).
public enum PaperLink {
    /// The arXiv paper a PDF is, by the identifier arXiv prints down its first page
    /// ("arXiv:2602.11106v1 [cs.LG] 11 Feb 2026"): its page, for a PDF saved as a file.
    public static func arXivPage(inText text: String) -> URL? {
        let start = String(text.prefix(6000))
        let modern = #/arXiv:\s?(\d{4}\.\d{4,5})(v\d+)?/#
        let older = #/arXiv:\s?([a-z\-]+(?:\.[A-Z]{2})?/\d{7})(v\d+)?/#
        if let match = start.firstMatch(of: modern) { return URL(string: "https://arxiv.org/abs/" + match.1) }
        if let match = start.firstMatch(of: older) { return URL(string: "https://arxiv.org/abs/" + match.1) }
        return nil
    }

    public static func landingPage(for url: URL) -> URL? {
        guard let host = url.host()?.lowercased(), var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        let path = url.path()
        if host == "arxiv.org" || host == "www.arxiv.org" || host == "export.arxiv.org" {
            // /pdf/2602.11106, /pdf/2602.11106v2, /pdf/2602.11106.pdf, /pdf/hep-th/9901001;
            // the paper as a web page: /html/2602.11106v1, /html/2602.11106v1/
            let prefix = ["/pdf/", "/html/"].first { path.hasPrefix($0) }
            guard let prefix else { return nil }
            var id = String(path.dropFirst(prefix.count))
            while id.hasSuffix("/") { id.removeLast() }
            if prefix == "/html/", let slash = id.firstIndex(of: "/"), id[..<slash].contains(".") { id = String(id[..<slash]) }
            if id.hasSuffix(".pdf") { id.removeLast(4) }
            guard !id.isEmpty else { return nil }
            return URL(string: "https://arxiv.org/abs/" + id)
        }
        if host == "openreview.net", path == "/pdf" {
            components.path = "/forum"
            return components.url
        }
        if host.hasSuffix("biorxiv.org") || host.hasSuffix("medrxiv.org"), path.hasSuffix(".full.pdf") {
            components.path = String(path.dropLast(".full.pdf".count))
            components.query = nil
            return components.url
        }
        if host == "aclanthology.org", path.hasSuffix(".pdf") {
            components.path = String(path.dropLast(4)) + "/"
            return components.url
        }
        return nil
    }
}
