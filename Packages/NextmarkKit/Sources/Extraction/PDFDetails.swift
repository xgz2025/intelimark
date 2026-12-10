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
#if canImport(FoundationXML)
import FoundationXML
#endif
import Model

/// What a PDF says of itself: its document info (Title, Author, Subject, Keywords) and
/// the XMP packet publishers embed (Dublin Core, PRISM, Crossmark). Kept apart from
/// PDFKit so the rules can be tested anywhere.
public struct PDFDetails: Sendable, Hashable {
    public var article: ArticleFields?
    /// What the file says it's about, for a PDF that isn't a paper (a paper's is its abstract).
    public var description: String?
    /// The date the paper says it appeared (PRISM's), never the file's own.
    public var publicationDate: Date?

    public init(article: ArticleFields? = nil, description: String? = nil, publicationDate: Date? = nil) {
        self.article = article
        self.description = description
        self.publicationDate = publicationDate
    }

    /// The document info dictionary's values, as PDFKit gives them.
    struct Info: Sendable, Hashable {
        var title: String?
        var author: String?
        var subject: String?
        var keywords: [String] = []
        var creationDate: Date?
    }

    /// The fields a PDF's XMP packet states.
    struct XMP: Sendable, Hashable {
        var title: String?
        var creators: [String] = []
        var description: String?
        var publisher: String?
        var venue: String?
        var doi: String?
        var keywords: [String] = []
        var date: Date?
    }

    /// The two put together: XMP first, as publishers write it with care; the Subject read
    /// as a citation (its journal and DOI) or as prose (an abstract, or a description).
    static func combining(info: Info, xmp: XMP?) -> PDFDetails {
        let xmp = xmp ?? XMP()
        let title = [xmp.title, info.title].lazy.compactMap { $0.flatMap(Self.cleaned) }
            .first { !PDFMetadataTitle.isPlaceholder($0) }
        var names = ArticleTags.authorNames(["citation_author": xmp.creators.flatMap { Self.people(in: $0) }])
        if names.isEmpty, let author = info.author { names = ArticleTags.authorNames(["citation_author": Self.people(in: author)]) }
        names = Array(names.filter { !Self.isPlaceholderAuthor($0) }.prefix(60))

        let subject = info.subject.flatMap(Self.cleaned)
        let citation = subject.flatMap { Self.isCitation($0) ? $0 : nil }
        let doi = xmp.doi.flatMap(ArticleTags.doi(from:)) ?? citation.flatMap(ArticleTags.doi(from:))
        // A citation's head is a journal only beside a DOI, or by its name ("Journal of…",
        // "Proceedings…"): "Annual Report, 2021" isn't one.
        let cited = citation.flatMap(Self.venue(inCitation:)).flatMap { head in
            citation.flatMap(ArticleTags.doi(from:)) != nil || Self.namesAJournal(head) ? head : nil
        }
        let venue = xmp.venue.flatMap(Self.cleaned) ?? cited
        let isPaper = doi != nil || venue != nil
        let prose = [xmp.description, subject].lazy.compactMap { $0.flatMap(Self.cleaned) }.first(where: Self.isProse)
        let abstract = isPaper ? prose.map { String(ArticleTags.cleanedAbstract($0).prefix(4000)) } : nil
        let keywords = ArticleTags.keywords(from: xmp.keywords + info.keywords)

        let article = ArticleFields(
            headline: title,
            author: names.isEmpty ? nil : names.joined(separator: ", "),
            publisher: xmp.publisher.flatMap(Self.cleaned),
            publishedAt: xmp.date ?? info.creationDate,
            abstract: abstract, venue: venue, doi: doi, keywords: keywords
        )
        let says = article.headline != nil || article.author != nil || article.isPaper
        return PDFDetails(
            article: says ? article : nil,
            description: isPaper ? nil : prose.map { String($0.prefix(1000)) },
            publicationDate: xmp.date
        )
    }

    static func cleaned(_ value: String) -> String? {
        let collapsed = value.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return collapsed.isEmpty ? nil : collapsed
    }

    /// One author field as its people: "Ann Lee; Bo Chen", "Ann Lee and Bo Chen",
    /// "Ann Lee, Bo Chen, Cai Wu". Scholar's "Lee, Ann" stays one person.
    static func people(in value: String) -> [String] {
        let pieces = value.split(separator: /\s*(?:;|&|\band\b|\bund\b|、)\s*/).map(String.init)
        return pieces.flatMap { piece -> [String] in
            let parts = piece.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let listed = parts.count >= 3 || (parts.count == 2 && parts.allSatisfy { $0.contains(" ") })
            return listed ? parts : [piece]
        }
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty }
    }

    /// Names tools and shared computers fill in on their own.
    static func isPlaceholderAuthor(_ name: String) -> Bool {
        let lowered = name.lowercased()
        let names: Set<String> = [
            "administrator", "admin", "windows user", "microsoft office user", "user", "owner", "author",
            "unknown", "staff", "default", "your name", "name", "guest",
        ]
        return names.contains(lowered) || lowered.hasPrefix("microsoft ") || lowered.hasSuffix(".docx")
    }

    /// A Subject that cites the paper ("Journal of Hydrology, 612 (2022) 128123.
    /// doi:10.1016/…", IEEE's "IEEE Trans…;2021;47;3;10.1109/…"), not a sentence about it.
    static func isCitation(_ value: String) -> Bool {
        guard value.count < 200 else { return false }
        if ArticleTags.doi(from: value) != nil { return true }
        let hasYear = value.contains(/\b(19|20)\d{2}\b/)
        let delimited = value.contains(",") || value.contains(";")
        return hasYear && delimited && value.firstMatch(of: /[a-z]{2,}\. [A-Z][a-z]/) == nil
    }

    /// The journal a citation starts with: what comes before its first comma or semicolon.
    static func venue(inCitation value: String) -> String? {
        let head = value.split(whereSeparator: { $0 == "," || $0 == ";" }).first
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        guard (3...120).contains(head.count), head.contains(where: \.isLetter), !head.contains(where: \.isNumber),
              !head.lowercased().hasPrefix("doi"), !head.contains("://")
        else { return nil }
        return head
    }

    static func namesAJournal(_ head: String) -> Bool {
        let words = [
            "journal", "proceedings", "transactions", "review", "letters", "conference", "symposium", "workshop",
            "annals", "bulletin", "magazine", "acta", "ieee", "acm", "nature", "science", "lancet", "plos",
            "zeitschrift", "revue", "revista", "学报", "期刊", "論文誌", "学会誌",
        ]
        let lowered = head.lowercased()
        return words.contains { lowered.contains($0) }
    }

    /// Sentences: a summary or a description, not a label or a list of terms.
    static func isProse(_ value: String) -> Bool {
        guard !isCitation(value) else { return false }
        let wide = value.unicodeScalars.filter { (0x3040...0x30FF).contains($0.value) || (0x3400...0x9FFF).contains($0.value) }.count
        if wide >= 20 { return true }
        let words = value.split(whereSeparator: \.isWhitespace).count
        return value.count >= 40 && words >= 6
    }
}

/// A PDF's XMP packet: RDF/XML, read with its prefixes resolved, so `dc:` and `prism:`
/// are found whatever a publisher's tool calls them. External entities are never loaded.
enum PDFXMP {
    /// Larger packets are a tool's history or thumbnails, not a paper's details.
    static let maxBytes = 1_000_000

    static func fields(fromXML data: Data) -> PDFDetails.XMP? {
        guard !data.isEmpty, data.count <= maxBytes else { return nil }
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = reader
        parser.parse()
        let values = reader.values
        guard !values.isEmpty else { return nil }

        func one(_ key: String) -> String? {
            let found = values[key] ?? []
            return (found.first { $0.lang == "x-default" } ?? found.first)?.value
        }
        func all(_ key: String) -> [String] { (values[key] ?? []).map(\.value) }

        var xmp = PDFDetails.XMP()
        xmp.title = one("dc:title")
        xmp.creators = all("dc:creator")
        xmp.description = one("dc:description")
        xmp.publisher = one("dc:publisher")
        xmp.venue = one("prism:publicationName")
        xmp.doi = ["prism:doi", "pdfx:doi", "crossmark:DOI", "pdfx:DOI", "prism:DOI"].lazy.compactMap(one).first
            ?? all("dc:identifier").first { ArticleTags.doi(from: $0) != nil }
        xmp.keywords = all("dc:subject") + all("pdf:Keywords") + all("prism:keyword")
        xmp.date = ["prism:coverDate", "prism:publicationDate", "prism:onlineDate"].lazy
            .compactMap { one($0).flatMap(ArticleTags.date(from:)) }.first
        return xmp
    }

    /// Collects each property of an `rdf:Description`: its text, each `rdf:li` of a list,
    /// or the description's own attributes.
    final class Reader: NSObject, XMLParserDelegate {
        static let rdf = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
        static let known: [(uri: String, prefix: String)] = [
            ("http://purl.org/dc/elements/1.1/", "dc"),
            ("http://ns.adobe.com/pdf/1.3/", "pdf"),
            ("http://prismstandard.org/namespaces/", "prism"),
            ("http://ns.adobe.com/pdfx/1.3/", "pdfx"),
            ("http://crossref.org/crossmark/1.0/", "crossmark"),
        ]

        static let usual: [String: String] = [
            "rdf": rdf, "dc": known[0].uri, "pdf": known[1].uri, "prism": known[2].uri + "basic/2.0/",
            "pdfx": known[3].uri, "crossmark": known[4].uri,
        ]

        private(set) var values: [String: [(value: String, lang: String?)]] = [:]
        private var scopes: [[String: String]] = []
        private var names: [String] = []
        private var property: String?
        private var propertyDepth = 0
        private var listed = false
        private var text = ""
        private var lang: String?

        private func resolve(_ qualified: String) -> String? {
            let parts = qualified.split(separator: ":", maxSplits: 1).map(String.init)
            let (prefix, local) = parts.count == 2 ? (parts[0], parts[1]) : ("", parts[0])
            let key = prefix.isEmpty ? "xmlns" : "xmlns:" + prefix
            // A packet's prefixes as tools write them, should a parser not pass on its declarations.
            guard let uri = scopes.reversed().lazy.compactMap({ $0[key] }).first ?? Self.usual[prefix] else { return nil }
            if uri == Self.rdf { return "rdf:" + local }
            guard let known = Self.known.first(where: { uri.hasPrefix($0.uri) }) else { return nil }
            return known.prefix + ":" + local
        }

        private func add(_ key: String, _ value: String, lang: String?) {
            guard let value = PDFDetails.cleaned(value), values[key, default: []].count < 60 else { return }
            values[key, default: []].append((String(value.prefix(4000)), lang))
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName qName: String?, attributes: [String: String] = [:]) {
            scopes.append(attributes.filter { $0.key == "xmlns" || $0.key.hasPrefix("xmlns:") })
            let name = resolve(elementName) ?? "?"
            if name == "rdf:Description" {
                for (attribute, value) in attributes where !attribute.hasPrefix("xmlns") {
                    if let key = resolve(attribute), !key.hasPrefix("rdf:") { add(key, value, lang: nil) }
                }
            }
            if property == nil, names.last == "rdf:Description", name != "?", !name.hasPrefix("rdf:") {
                property = name
                propertyDepth = names.count
                listed = false
                text = ""
            } else if property != nil, name == "rdf:li" {
                text = ""
                lang = attributes["xml:lang"]
            }
            names.append(name)
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if property != nil, text.count < 8000 { text += string }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            let name = names.popLast()
            _ = scopes.popLast()
            guard let property else { return }
            if name == "rdf:li" {
                add(property, text, lang: lang)
                listed = true
                text = ""
                lang = nil
            } else if names.count == propertyDepth {
                if !listed { add(property, text, lang: nil) }
                self.property = nil
                text = ""
            }
        }
    }
}
