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
        "citation_keywords", "dc.subject",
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
                ?? tags["dc.identifier"]?.lazy.compactMap(doi(from:)).first,
            // A story's tags are a site's search words; a paper's are its own.
            keywords: scholarly ? keywords(from: (tags["citation_keywords"] ?? []) + (tags["dc.subject"] ?? [])) : nil
        )
    }

    /// A paper's keywords, each once: lists split ("ML; vision", "ML, vision"), their label
    /// dropped ("Keywords:", "Index Terms—", "关键词："), at most 20. Nil when there are none.
    static func keywords(from values: [String]) -> [String]? {
        var found: [String] = []
        var seen: Set<String> = []
        for value in values {
            var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if let label = text.firstMatch(of: /^(?i:key\s*words?|index\s+terms|关键词|關鍵詞|キーワード)(?:\s*[:：—–-]\s*|\s+)/) {
                text = String(text[label.range.upperBound...])
            }
            for piece in text.split(whereSeparator: { ";,；，、\n".contains($0) }) {
                let term = piece.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".·•")))
                guard (2...80).contains(term.count), !term.contains("://"), seen.insert(term.lowercased()).inserted else { continue }
                found.append(term)
                if found.count == 20 { return found }
            }
        }
        return found.isEmpty ? nil : found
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

    /// The DOI a paper's page names in its own data, where its tags don't (IEEE's, whose
    /// scripts hold it as `"doi":"10.1109/…"`). Not a DOI it links to: those are often the
    /// papers it cites.
    static func doi(fromPage html: String) -> String? {
        let start = String(html.prefix(400_000))
        guard let match = start.firstMatch(of: #/"doi"\s*:\s*"(10\.\d{4,9}/[^"\s]+)"/#.ignoresCase()) else { return nil }
        return String(match.output.1)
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
        return publisherPage(host: host, path: path, components: components)
    }

    /// A paper's web page, not its file (arXiv's HTML): its own words are kept, and only
    /// what its tags leave out comes from the paper's page.
    public static func isWebPage(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        return ["arxiv.org", "www.arxiv.org", "export.arxiv.org"].contains(host) && url.path().hasPrefix("/html/")
    }

    /// A publisher's reader for a paper (ACM's eReader, Wiley's, Taylor & Francis's and
    /// SAGE's `/doi/epdf/` and `/doi/reader/`): a viewer of the PDF, not an article page.
    public static func isReader(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        let doiHosts = ["dl.acm.org", "onlinelibrary.wiley.com", "www.tandfonline.com", "tandfonline.com", "journals.sagepub.com"]
        guard doiHosts.contains(host) || host.hasSuffix(".onlinelibrary.wiley.com") else { return false }
        return ["/doi/epdf/", "/doi/reader/"].contains { url.path().hasPrefix($0) }
    }

    /// What a reader shows, to keep for reading offline: the paper's PDF, and its full text
    /// as a web page (ACM's `/doi/fullHtml/`, the others' `/doi/full/`).
    public static func readerFiles(for url: URL) -> (pdf: URL?, fullText: URL?) {
        guard isReader(url), let host = url.host()?.lowercased(),
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let doi = doi(in: url)
        else { return (nil, nil) }
        components.query = nil
        components.fragment = nil
        func at(_ path: String) -> URL? {
            components.path = path + doi
            return components.url
        }
        let isWiley = host.contains("wiley.com")
        return (at(isWiley ? "/doi/pdfdirect/" : "/doi/pdf/"), at(host == "dl.acm.org" ? "/doi/fullHtml/" : "/doi/full/"))
    }

    /// The DOI a publisher's link spells out (ACM's, Wiley's, Springer's, PLOS's): for the
    /// DOI lookup when the publisher's own page turns Laterwise away.
    public static func doi(in url: URL) -> String? {
        guard let host = url.host()?.lowercased() else { return nil }
        let path = url.path().removingPercentEncoding ?? url.path()
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let candidates: [String?] = [
            host.hasSuffix("plos.org") ? query.first { $0.name == "id" }?.value : nil,
            path,
        ]
        for case let text? in candidates {
            guard let match = text.firstMatch(of: #/10\.\d{4,9}/[^\s"<>?#]+/#) else { continue }
            var doi = String(match.output)
            for suffix in [".pdf", "/pdf", "/full", "/abstract"] where doi.lowercased().hasSuffix(suffix) {
                doi.removeLast(suffix.count)
            }
            return doi.trimmingCharacters(in: CharacterSet(charactersIn: "./,;"))
        }
        return nil
    }

    /// The page of a paper by its file's link, at the publishers and proceedings most
    /// papers are read from (Docs/release_1.1.0.md §2.4). Each rule is the link's own
    /// shape; a page that turns Laterwise away leaves the PDF as it was.
    static func publisherPage(host: String, path: String, components: URLComponents) -> URL? {
        var page = components
        page.fragment = nil
        func withPath(_ newPath: String, query: [URLQueryItem]? = nil) -> URL? {
            page.path = newPath
            page.queryItems = query
            return page.url
        }
        func dropping(_ suffix: String, from text: String) -> String? {
            text.hasSuffix(suffix) ? String(text.dropLast(suffix.count)) : nil
        }
        let query = components.queryItems ?? []
        func value(_ name: String) -> String? {
            query.first { $0.name.lowercased() == name }?.value.flatMap { $0.isEmpty ? nil : $0 }
        }

        // ACM, Wiley, Taylor & Francis, SAGE: /doi/pdf/<doi> and its kin.
        let doiHosts = ["dl.acm.org", "onlinelibrary.wiley.com", "www.tandfonline.com", "tandfonline.com", "journals.sagepub.com"]
        if doiHosts.contains(host) || host.hasSuffix(".onlinelibrary.wiley.com") {
            for prefix in ["/doi/pdf/", "/doi/epdf/", "/doi/pdfdirect/", "/doi/reader/"] where path.hasPrefix(prefix) {
                let doi = String(path.dropFirst(prefix.count))
                guard doi.hasPrefix("10.") else { return nil }
                return withPath((host.contains("tandfonline") ? "/doi/full/" : "/doi/") + doi)
            }
            return nil
        }
        switch host {
        case "ieeexplore.ieee.org":
            // /stamp/stamp.jsp?tp=&arnumber=1234567
            guard path.hasPrefix("/stamp/"), let number = value("arnumber"), number.allSatisfy(\.isNumber) else { return nil }
            return withPath("/document/\(number)/")
        case "link.springer.com":
            // /content/pdf/10.1007/s00000-026-0000-0.pdf; a book's chapter: /chapter/.
            guard path.hasPrefix("/content/pdf/"), let file = dropping(".pdf", from: String(path.dropFirst("/content/pdf/".count))),
                  file.hasPrefix("10.")
            else { return nil }
            return withPath((file.hasPrefix("10.1007/978") ? "/chapter/" : "/article/") + file)
        case "www.nature.com", "nature.com":
            guard path.hasPrefix("/articles/"), let article = dropping(".pdf", from: path) else { return nil }
            return withPath(article)
        case "www.sciencedirect.com", "sciencedirect.com":
            // /science/article/pii/S0000000000000000/pdfft?md5=…
            guard path.hasPrefix("/science/article/pii/"), let range = path.range(of: "/pdf") else { return nil }
            return withPath(String(path[..<range.lowerBound]))
        case "www.ncbi.nlm.nih.gov", "pmc.ncbi.nlm.nih.gov":
            // /pmc/articles/PMC1234567/pdf/name.pdf, /articles/PMC1234567/pdf/name.pdf
            guard let range = path.range(of: "/pdf/"), path[..<range.lowerBound].contains("/PMC") else { return nil }
            return withPath(String(path[..<range.lowerBound]) + "/")
        case "journals.plos.org":
            // /plosone/article/file?id=10.1371/journal.pone.0000000&type=printable
            guard let base = dropping("/article/file", from: path), let id = value("id") else { return nil }
            return withPath(base + "/article", query: [URLQueryItem(name: "id", value: id)])
        case "www.mdpi.com", "mdpi.com":
            // /2076-3417/16/3/1234/pdf?version=…
            guard let article = dropping("/pdf", from: path) else { return nil }
            return withPath(article)
        case "www.frontiersin.org", "frontiersin.org":
            guard path.contains("/articles/"), let article = dropping("/pdf", from: path) else { return nil }
            return withPath(article)
        case "papers.ssrn.com":
            // /sol3/Delivery.cfm?abstractid=1234567 (or …/Delivery.cfm/SSRN_ID…pdf?abstractid=…)
            guard path.lowercased().hasPrefix("/sol3/delivery.cfm"), let number = value("abstractid") ?? value("abstract_id"),
                  number.allSatisfy(\.isNumber)
            else { return nil }
            return withPath("/sol3/papers.cfm", query: [URLQueryItem(name: "abstract_id", value: number)])
        case "proceedings.neurips.cc", "papers.nips.cc":
            // …/file/<hash>-Paper-Conference.pdf → …/hash/<hash>-Abstract-Conference.html
            guard path.contains("/file/"), path.hasSuffix(".pdf"), path.contains("-Paper") else { return nil }
            let html = path.replacingOccurrences(of: "/file/", with: "/hash/")
                .replacingOccurrences(of: "-Paper", with: "-Abstract")
            return withPath(String(html.dropLast(4)) + ".html")
        case "proceedings.mlr.press":
            // /v235/name24a.pdf, /v235/name24a/name24a.pdf → /v235/name24a.html
            let parts = path.split(separator: "/").map(String.init)
            guard parts.count >= 2, parts[0].hasPrefix("v"), let name = dropping(".pdf", from: parts[parts.count - 1]) else {
                return nil
            }
            return withPath("/\(parts[0])/\(name).html")
        case "openaccess.thecvf.com":
            // /content/CVPR2026/papers/Name_CVPR_2026_paper.pdf → /content/CVPR2026/html/Name_CVPR_2026_paper.html
            guard path.contains("/papers/"), let file = dropping(".pdf", from: path) else { return nil }
            return withPath(file.replacingOccurrences(of: "/papers/", with: "/html/") + ".html")
        case "www.jstage.jst.go.jp":
            // /article/<journal>/<volume>/<issue>/<id>/_pdf(/-char/ja) → /_article(/-char/ja)
            guard path.hasPrefix("/article/"), let range = path.range(of: "/_pdf") else { return nil }
            return withPath(path.replacingCharacters(in: range, with: "/_article"))
        default:
            // Open Journal Systems (AAAI's and thousands of journals'): /article/download/N/M → /article/view/N.
            if let range = path.range(of: #"/article/download/\d+(/\d+)?/?$"#, options: .regularExpression) {
                let numbers = path[range].split(separator: "/").dropFirst(2)
                guard let article = numbers.first else { return nil }
                return withPath(String(path[..<range.lowerBound]) + "/article/view/\(article)")
            }
            return nil
        }
    }
}
