//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import CoreGraphics
import Foundation
import ImageIO
import Model
import UniformTypeIdentifiers

/// An article's own elements, for a reading copy (Docs/release_1.1.0.md §5.13, O1): its
/// paragraphs, headings, lists, quotes, tables and pictures, as clean HTML with no
/// scripts, styles, frames, forms, trackers or the page's navigation, comments and ads.
public struct ReaderArticle: Sendable, Equatable {
    /// The page's first heading, or its `<title>`: a name when the page's tags give none.
    public var heading: String?
    /// The article's HTML. Each picture is `<img data-lw-image="n" alt="…">`, `n` its
    /// place in `images`, for the copy to point at the picture it keeps.
    public var html: String
    /// The pictures' addresses, in the order they appear.
    public var images: [URL]
    /// Its words, as read: how much there is to read.
    public var text: String
    /// The page's language, as its `<html lang>` gives it.
    public var language: String?
    /// Whether the page reads right to left (Arabic, Hebrew).
    public var isRightToLeft: Bool = false

    /// Words to read: those between spaces, and each Chinese or Japanese character.
    public var wordCount: Int { ReaderHTML.wordCount(of: text) }

    /// Enough to be worth reading as an article: not a page of links, a sign-in or a
    /// short note.
    public var isReadable: Bool { ReaderHTML.weightedLength(of: text) >= 500 }
}

public enum ReaderHTML {
    /// The article in a page's HTML, or nil where none is found. `baseURL` is the page's
    /// address, for its links and pictures.
    /// A PDF viewer's page (PDF.js, which publishers' readers are built on): its words are
    /// scattered pieces of a page's lines, drawn only for the pages scrolled to, not an
    /// article to read.
    public static func isPDFViewer(_ html: String) -> Bool {
        html.contains("textLayer") && (html.contains("data-page-number") || html.contains("pdfViewer"))
    }

    public static func article(fromHTML html: String, baseURL: URL) -> ReaderArticle? {
        let root = Node.parse(html)
        let heading = (root.first { $0.name == "h1" }?.textContent).map(HTMLText.collapseWhitespace).flatMap { $0.isEmpty ? nil : $0 }
            ?? (root.first { $0.name == "title" }?.textContent).map(HTMLText.collapseWhitespace).flatMap { $0.isEmpty ? nil : $0 }
        let base = (root.first { $0.name == "base" }?.attributes["href"]).flatMap { URL(string: $0, relativeTo: baseURL)?.absoluteURL } ?? baseURL
        let body = root.first { $0.name == "body" } ?? root
        let document = root.first { $0.name == "html" }
        recoverPictures(in: body)
        prune(body)
        guard let content = mainContent(in: body) else { return nil }
        var writer = Writer(base: base, title: heading)
        for node in content { writer.write(node) }
        let text = HTMLText.collapseWhitespace(writer.text)
        guard !text.isEmpty else { return nil }
        let language = (document?.attributes["lang"]).map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty || $0.count > 20 ? nil : $0 }
        let direction = (document?.attributes["dir"] ?? body.attributes["dir"])?.lowercased()
        return ReaderArticle(
            heading: heading, html: writer.html, images: writer.images, text: text, language: language,
            isRightToLeft: direction == "rtl"
        )
    }

    // MARK: What it says first

    /// What an article says first, for a page that doesn't describe itself: its abstract
    /// where it has one (a paper's, a report's), else its first paragraph that says
    /// something; a few sentences of either. Nil where neither is found.
    public static func lead(fromHTML html: String) -> String? {
        let root = Node.parse(html)
        let body = root.first { $0.name == "body" } ?? root
        prune(body)
        if let abstract = body.first(where: isAbstract) {
            let text = HTMLText.collapseWhitespace(textOutsideHeadings(abstract))
            let cleaned = ArticleTags.cleanedAbstract(text)
            if weightedLength(of: cleaned) >= 80 { return sentences(of: cleaned, count: 4, maxCharacters: 600) }
        }
        guard let content = mainContent(in: body) else { return nil }
        let paragraphs = content.flatMap { node in node.name == "p" ? [node] : node.all { $0.name == "p" } }
        for paragraph in paragraphs {
            let text = HTMLText.collapseWhitespace(paragraph.textContent)
            guard weightedLength(of: text) >= 80, linkDensity(of: paragraph) < 0.3, !PageText.isFurniture(text) else { continue }
            return sentences(of: text, count: 3, maxCharacters: 450)
        }
        return nil
    }

    /// An abstract by its name (`ltx_abstract`, `article-abstract`, `role="doc-abstract"`),
    /// or a section headed so.
    static func isAbstract(_ node: Node) -> Bool {
        guard ["div", "section", "blockquote", "p", "article"].contains(node.name) else { return false }
        if node.attributes["role"]?.lowercased() == "doc-abstract" { return true }
        let names = [node.attributes["class"], node.attributes["id"]].compactMap { $0 }.joined(separator: " ")
        if matches(abstractName, names) { return true }
        guard node.name == "section" || node.name == "div",
              let heading = node.children.first(where: { $0.name != "#text" || !$0.text.allSatisfy(\.isWhitespace) }),
              ["h1", "h2", "h3", "h4", "h5", "h6"].contains(heading.name)
        else { return false }
        return abstractHeadings.contains(HTMLText.collapseWhitespace(heading.textContent).lowercased())
    }

    static let abstractName = HTMLText.regex(#"(^|[\s_-])abstract([\s_-]|$)"#)
    static let abstractHeadings: Set<String> = ["abstract", "summary", "摘要", "概要", "要旨", "zusammenfassung", "résumé", "resumen"]

    /// An element's words, less its headings' ("Abstract").
    static func textOutsideHeadings(_ node: Node) -> String {
        if node.name == "#text" { return HTMLText.decodeEntities(node.text) }
        if ["h1", "h2", "h3", "h4", "h5", "h6"].contains(node.name) { return " " }
        let inner = node.children.map(textOutsideHeadings).joined()
        return ["p", "div", "br", "li"].contains(node.name) ? " \(inner) " : inner
    }

    /// The first `count` sentences of `text`, at most about `maxCharacters` long (cut at a
    /// word, with "…", where the first is longer).
    static func sentences(of text: String, count: Int, maxCharacters: Int) -> String {
        var result = ""
        var taken = 0
        var start = text.startIndex
        let ends = text.matches(of: #/[.!?。！？](?=\s|$)/#)
        for end in ends {
            let sentence = text[start..<end.range.upperBound]
            if !result.isEmpty, result.count + sentence.count > maxCharacters { break }
            result += sentence
            start = end.range.upperBound
            taken += 1
            if taken == count { break }
        }
        if result.isEmpty { result = text }
        result = result.trimmingCharacters(in: .whitespaces)
        guard result.count > maxCharacters else { return result }
        let cut = result.prefix(maxCharacters)
        let word = cut.lastIndex(where: \.isWhitespace).map { cut[..<$0] } ?? cut
        return word.trimmingCharacters(in: .whitespaces) + "…"
    }

    // MARK: Measures

    static func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xAC00...0xD7AF, 0x20000...0x2FA1F: true
        default: false
        }
    }

    /// Characters, a Chinese, Japanese or Korean one counting as three: one says about
    /// as much as a short English word.
    public static func weightedLength(of text: String) -> Int {
        text.unicodeScalars.reduce(0) { sum, scalar in
            scalar.properties.isWhitespace ? sum : sum + (isCJK(scalar) ? 3 : 1)
        }
    }

    static let punctuation: Set<Unicode.GeneralCategory> = [
        .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation, .initialPunctuation,
        .finalPunctuation, .otherPunctuation,
    ]

    static func wordCount(of text: String) -> Int {
        var count = 0
        var inWord = false
        for scalar in text.unicodeScalars {
            if isCJK(scalar) {
                count += 1
                inWord = false
            } else if scalar.properties.isWhitespace {
                inWord = false
            } else if !inWord, !punctuation.contains(scalar.properties.generalCategory) {
                count += 1
                inWord = true
            }
        }
        return count
    }

    // MARK: Pictures the page hides from a plain reading

    /// Brings out the article's pictures that pruning would take with what holds them: a
    /// picture whose address is only on its `<picture>`'s `<source>`, one in a button
    /// that enlarges it (a figure you tap to zoom), and one only in a `<noscript>` (shown
    /// by a script in place of a placeholder).
    static func recoverPictures(in node: Node) {
        var index = 0
        while index < node.children.count {
            let child = node.children[index]
            switch child.name {
            case "picture":
                foldSources(of: child)
            case "button" where isEnlargeButton(child):
                // A button that shows its figure larger gives just its pictures; any other
                // button is dropped. Not its own icon (a magnifier), which the page sizes small.
                let pictures = child.all { $0.name == "img" || $0.name == "picture" }.filter { picture in
                    guard picture.name == "img" else { return true }
                    let sides = [picture.attributes["width"], picture.attributes["height"]].compactMap { $0.flatMap { Int($0) } }
                    return picture.parent?.name != "picture" && sides.allSatisfy { $0 >= ReaderPicture.smallestDrawing }
                }
                if !pictures.isEmpty {
                    pictures.forEach { if $0.name == "picture" { foldSources(of: $0) } }
                    let holder = Node(name: "span")
                    pictures.forEach(holder.append)
                    holder.parent = node
                    node.children[index] = holder
                }
            case "object":
                // A figure shown as an object (arXiv's SVG figures): its picture, sized as shown.
                if let address = child.attributes["data"], isPictureObject(child.attributes) {
                    var attributes = ["src": address]
                    for key in ["width", "height"] { attributes[key] = child.attributes[key] }
                    attributes["alt"] = child.attributes["aria-label"] ?? child.attributes["title"] ?? ""
                    let image = Node(name: "img", attributes: attributes)
                    image.parent = node
                    node.children[index] = image
                }
            case "noscript":
                // Its pictures, where what's beside it shows none with an address of its own.
                let raw = child.children.map(\.text).joined()
                if raw.range(of: "<img", options: .caseInsensitive) != nil,
                   let parent = child.parent, !parent.all(where: { $0.name == "img" }).contains(where: { pictureAddress($0.attributes) != nil }) {
                    let pictures = Node.parse(raw).all { $0.name == "img" }.filter { pictureAddress($0.attributes) != nil }
                    if !pictures.isEmpty {
                        let holder = Node(name: "span")
                        pictures.forEach(holder.append)
                        holder.parent = node
                        node.children[index] = holder
                    }
                }
            default:
                break
            }
            recoverPictures(in: node.children[index])
            index += 1
        }
    }

    /// The most a drawn figure's address may hold.
    static let maxDrawnFigure = 400_000

    /// A chart the page drew, as the Safari extension or the share sheet keep it in the
    /// page they send (`data-laterwise-drawing`): an SVG drawing or a PNG, in its address.
    /// Not a page's own `data:` placeholder, which isn't marked.
    static func drawnFigure(_ attributes: [String: String]) -> URL? {
        guard attributes["data-laterwise-drawing"] != nil, let source = attributes["src"], source.count <= maxDrawnFigure,
              source.hasPrefix("data:image/svg+xml") || source.hasPrefix("data:image/png")
        else { return nil }
        return URL(string: source)
    }

    /// An `<object>` that shows a picture: one typed as a picture, or whose file is one.
    static func isPictureObject(_ attributes: [String: String]) -> Bool {
        guard let address = attributes["data"]?.trimmingCharacters(in: .whitespaces), !address.isEmpty,
              !address.lowercased().hasPrefix("data:"), !address.lowercased().hasPrefix("blob:")
        else { return false }
        if let type = attributes["type"]?.lowercased() { return type.hasPrefix("image/") }
        let path = (URL(string: address)?.path() ?? address).lowercased()
        return [".svg", ".png", ".jpg", ".jpeg", ".gif", ".webp"].contains { path.hasSuffix($0) }
    }

    /// A button that shows its figure larger: one in a figure, or named for zooming, or
    /// holding a picture the page sizes as a figure. Not a control with an icon (sharing,
    /// a menu, a carousel's arrows), which pruning drops whole.
    static func isEnlargeButton(_ button: Node) -> Bool {
        let names = [button.attributes["class"], button.attributes["id"], button.attributes["aria-label"], button.attributes["title"]]
            .compactMap { $0 }.joined(separator: " ")
        if matches(unlikely, names) { return false }
        var ancestor = button.parent
        while let node = ancestor {
            if node.name == "figure" { return true }
            ancestor = node.parent
        }
        if matches(enlargeName, names) { return true }
        return button.all { $0.name == "img" }.contains { image in
            [image.attributes["width"], image.attributes["height"]].compactMap { $0.flatMap { Int($0) } }
                .contains { $0 >= ReaderPicture.smallestDrawing * 2 }
        }
    }

    static let enlargeName = HTMLText.regex(#"(?i)zoom|enlarge|expand|lightbox|full-?screen|gallery|figure"#)

    /// A `<picture>`'s picture without a set of its own takes its source's: the first one
    /// for any screen (no `media`), not a drawing.
    static func foldSources(of picture: Node) {
        guard let image = picture.first(where: { $0.name == "img" }),
              image.attributes["srcset"] == nil, image.attributes["data-srcset"] == nil
        else { return }
        let sources = picture.all { $0.name == "source" }
        guard let source = sources.first(where: { $0.attributes["media"] == nil && !($0.attributes["type"] ?? "").contains("svg") }),
              let set = source.attributes["data-srcset"] ?? source.attributes["srcset"], !set.isEmpty
        else { return }
        image.attributes["data-srcset"] = set
    }

    /// The best address a picture gives: a lazy-loaded one's real address, the largest of
    /// a set up to 2,000 pixels wide, else its `src`; never one written into the page.
    static func pictureAddress(_ attributes: [String: String]) -> String? {
        let candidates = [
            largest(inSet: attributes["data-srcset"]), largest(inSet: attributes["srcset"]),
            attributes["data-src"], attributes["data-original"], attributes["data-lazy-src"], attributes["data-url"],
            attributes["data-hi-res-src"], attributes["src"],
        ]
        return candidates.lazy.compactMap { $0 }.map { HTMLText.decodeEntities($0).trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.lowercased().hasPrefix("data:") && !$0.lowercased().hasPrefix("blob:") }
    }

    // MARK: Pruning

    /// Elements that are never part of the article's text.
    static let dropped: Set<String> = [
        "script", "style", "noscript", "template", "iframe", "frame", "frameset", "object", "embed", "applet",
        "form", "input", "button", "select", "option", "textarea", "label", "fieldset", "nav", "aside", "footer",
        "header", "svg", "canvas", "video", "audio", "source", "track", "dialog", "menu", "link", "meta",
        "head", "title", "base", "map", "area", "portal",
        // A formula's TeX or other source, beside the formula shown.
        "annotation", "annotation-xml",
    ]
    static let unlikely = HTMLText.regex(
        #"comment|disqus|discuss|reply|related|recommend|more-stories|read-more|readmore|sidebar|side-bar|widget|sponsor|promo|advert|\bads?\b|\bad[-_]|[-_]ad\b|banner|share|sharing|social|subscribe|newsletter|signup|sign-up|cookie|consent|gdpr|popup|modal|overlay|breadcrumb|pagination|pager|footer|masthead|navbar|menu|toolbar|outbrain|taboola|byline-share|author-bio|tags?-list|print-only|skip-link|visually-hidden|sr-only"#
    )
    static let likely = HTMLText.regex(#"article|body|content|entry|hentry|h-entry|main|post|story|text|prose|blog"#)

    static func matches(_ regex: NSRegularExpression, _ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    /// Takes away what isn't the article's: scripts and frames, forms, the page's
    /// navigation, comments, sharing and ads, and what's hidden.
    static func prune(_ node: Node) {
        node.children.removeAll { child in
            guard child.name != "#text" else { return false }
            if dropped.contains(child.name) { return true }
            let attributes = child.attributes
            if attributes["hidden"] != nil || attributes["aria-hidden"] == "true" { return true }
            if let style = attributes["style"]?.lowercased().filter({ !$0.isWhitespace }),
               style.contains("display:none") || style.contains("visibility:hidden") {
                return true
            }
            if let role = attributes["role"]?.lowercased(),
               ["navigation", "complementary", "banner", "contentinfo", "dialog", "alertdialog", "menu", "search"].contains(role) {
                return true
            }
            if isTemplateNote(attributes["class"]) { return true }
            let names = [attributes["class"], attributes["id"]].compactMap { $0 }.joined(separator: " ")
            if !["body", "article", "main"].contains(child.name), matches(unlikely, names), !matches(likely, names),
               !isFigureFrame(child) {
                return true
            }
            return false
        }
        for child in node.children { prune(child) }
    }

    /// A LaTeX template's note about the paper's printing, as arXiv shows it in the margin
    /// (`ltx_note ltx_role_shortheadings`: "shortheadings: Title / Author", `firstpage: 1`):
    /// not the paper's. Only those known to be a print layout's: any other note (a
    /// footnote, its mark or text, an affiliation, thanks) is the paper's words, and a
    /// highlight across one must find it in the copy.
    static func isTemplateNote(_ classes: String?) -> Bool {
        guard let classes, classes.contains("ltx_note") else { return false }
        let names = classes.split(whereSeparator: \.isWhitespace)
        guard names.contains("ltx_note") else { return false }
        return names.contains { templateNoteRoles.contains(String($0)) }
    }

    static let templateNoteRoles: Set<String> = [
        "ltx_role_shortheadings", "ltx_role_firstpage", "ltx_role_lastpage", "ltx_role_jmlrheading",
        "ltx_role_runningtitle", "ltx_role_runningauthor", "ltx_role_runninghead", "ltx_role_headings",
    ]

    /// A figure, or a frame in one, that holds the figure's picture, whatever its name
    /// says (Apple Newsroom's photos are in an `image-sharesheet`, its galleries in an
    /// `image-shareheet-gallery`). Not a sharing bar's icons: the picture is one shown
    /// at several sizes or sized as a figure.
    static func isFigureFrame(_ node: Node) -> Bool {
        var inFigure = node.name == "figure"
        var ancestor = node.parent
        while !inFigure, let next = ancestor {
            inFigure = next.name == "figure"
            ancestor = next.parent
        }
        guard inFigure else { return false }
        return node.first { candidate in
            if candidate.name == "picture" { return true }
            guard candidate.name == "img" else { return false }
            let attributes = candidate.attributes
            if attributes["srcset"] != nil || attributes["data-srcset"] != nil { return true }
            return [attributes["width"], attributes["height"]].compactMap { $0.flatMap { Int($0) } }
                .contains { $0 >= ReaderPicture.smallestDrawing * 2 }
        } != nil
    }

    // MARK: Finding the article

    /// Where a site keeps the article's text, by the names sites give it.
    static let bodyNames = HTMLText.regex(
        #"(^|\s)(ltx_document|article-?body|article__body|articlebody|article-content|article__content|entry-content|post-content|post-body|post__content|story-body|story-content|storycontent|c-entry-content|rich-text|body-text|main-text|article-text|news-text|content-body|td-post-content)(\s|$)"#
    )

    /// The article's elements: its own container where the page names one, else the
    /// element whose paragraphs hold the most text (and its siblings that read on).
    static func mainContent(in body: Node) -> [Node]? {
        let named = body.all { node in
            node.attributes["itemprop"]?.lowercased() == "articlebody"
                || matches(bodyNames, [node.attributes["class"], node.attributes["id"]].compactMap { $0 }.joined(separator: " "))
        }
        if let container = named.max(by: { weightedLength(of: $0.textContent) < weightedLength(of: $1.textContent) }),
           weightedLength(of: container.textContent) >= 500 {
            return [container]
        }
        // Score each paragraph's container, and less its container's (Readability's way).
        var scores: [ObjectIdentifier: Double] = [:]
        var candidates: [Node] = []
        // The paragraphs' text each element holds, at any depth.
        var held: [ObjectIdentifier: Int] = [:]
        for paragraph in body.all(where: { ["p", "pre", "td", "blockquote"].contains($0.name) }) {
            let text = HTMLText.collapseWhitespace(paragraph.textContent)
            let length = weightedLength(of: text)
            guard length >= 25 else { continue }
            let commas = text.reduce(0) { $0 + (",，、。;；".contains($1) ? 1 : 0) }
            let score = 1 + Double(commas) + min(Double(length) / 100, 3)
            var ancestor = paragraph.parent
            var level = 1.0
            while let node = ancestor {
                let key = ObjectIdentifier(node)
                held[key, default: 0] += length
                if level <= 3 {
                    if scores[key] == nil {
                        scores[key] = baseScore(node.name)
                        candidates.append(node)
                    }
                    scores[key, default: 0] += score / (level == 1 ? 1 : level == 2 ? 2 : level * 3)
                }
                ancestor = node.parent
                level += 1
            }
        }
        let ranked = candidates.map { node in (node, (scores[ObjectIdentifier(node)] ?? 0) * (1 - linkDensity(of: node))) }
        guard let best = ranked.max(by: { $0.1 < $1.1 }) else {
            // No paragraphs: the page's text as it is, unless it's a list of links.
            return weightedLength(of: body.textContent) > 0 && linkDensity(of: body) < 0.5 ? [body] : nil
        }
        var (top, topScore) = best
        // A document in sections (a paper, a manual): its best paragraphs are in one
        // section, a few levels down; the article is the section or article above that
        // holds the others too (arXiv's papers came out as one appendix).
        while let parent = top.parent, parent !== body, ["section", "article", "main"].contains(parent.name),
              Double(held[ObjectIdentifier(parent)] ?? 0) >= Double(held[ObjectIdentifier(top)] ?? 0) * 1.25,
              linkDensity(of: parent) < 0.33 {
            top = parent
            topScore = max(topScore, ranked.first { $0.0 === parent }?.1 ?? 0)
        }
        // Inside the page's article (`<article>`, or an element marked as one), all of its
        // paragraphs are the article's: a story shown in parts (Medium's, split at each
        // section break, came out from its fourth chapter on) is taken whole, through the
        // wrappers that hold no more text than their part.
        if let boundary = articleBoundary(of: top, below: body) {
            var node = top
            while node !== boundary, let parent = node.parent, parent !== body {
                node = parent
                let (holds, before) = (held[ObjectIdentifier(parent)] ?? 0, held[ObjectIdentifier(top)] ?? 0)
                if holds - before >= max(100, before / 20), linkDensity(of: parent) < 0.33 {
                    top = parent
                    topScore = max(topScore, ranked.first { $0.0 === parent }?.1 ?? 0)
                }
            }
        }
        // Siblings that read on from it: well scored, or paragraphs of their own.
        guard let parent = top.parent, top !== body else { return [top] }
        let threshold = max(10, topScore * 0.2)
        let rankedScores = Dictionary(ranked.map { (ObjectIdentifier($0.0), $0.1) }, uniquingKeysWith: { first, _ in first })
        return parent.children.filter { sibling in
            if sibling === top { return true }
            if (rankedScores[ObjectIdentifier(sibling)] ?? 0) >= threshold { return true }
            if sibling.name == "p" {
                let text = HTMLText.collapseWhitespace(sibling.textContent)
                let density = linkDensity(of: sibling)
                return (weightedLength(of: text) > 80 && density < 0.25)
                    || (weightedLength(of: text) > 0 && density == 0 && text.range(of: #"[.!?。！？]\s*$"#, options: .regularExpression) != nil)
            }
            return false
        }
    }

    /// The article `node` is in, short of `body`: the nearest `<article>`, or element
    /// that says it's one (`role="article"`, a schema.org article's `itemtype`).
    static func articleBoundary(of node: Node, below body: Node) -> Node? {
        var ancestor = node.parent
        while let current = ancestor, current !== body {
            if current.name == "article" || current.attributes["role"]?.lowercased() == "article"
                || current.attributes["itemtype"].map({ matches(articleType, $0) }) == true {
                return current
            }
            ancestor = current.parent
        }
        return nil
    }

    static let articleType = HTMLText.regex(#"schema\.org/(Article|NewsArticle|BlogPosting|ScholarlyArticle|Report|TechArticle)\b"#)

    static func baseScore(_ name: String) -> Double {
        switch name {
        case "article", "main", "section": 8
        case "div": 5
        case "pre", "td", "blockquote": 3
        case "address", "ol", "ul", "dl", "dd", "dt", "li", "form": -3
        case "h1", "h2", "h3", "h4", "h5", "h6", "th": -5
        default: 0
        }
    }

    /// How much of an element's text is links: a list of links isn't an article.
    static func linkDensity(of node: Node) -> Double {
        let length = weightedLength(of: node.textContent)
        guard length > 0 else { return 0 }
        let linked = node.all { $0.name == "a" }.reduce(0) { $0 + weightedLength(of: $1.textContent) }
        return min(1, Double(linked) / Double(length))
    }

    // MARK: Writing

    /// Elements kept as they are.
    static let kept: Set<String> = [
        "p", "h2", "h3", "h4", "h5", "h6", "ul", "ol", "li", "dl", "dt", "dd", "blockquote", "pre", "code", "em", "i",
        "strong", "b", "u", "s", "del", "ins", "mark", "small", "sub", "sup", "br", "hr", "a", "figure", "figcaption",
        "table", "thead", "tbody", "tfoot", "tr", "td", "th", "caption", "abbr", "cite", "q", "time", "kbd", "var",
        "samp", "ruby", "rt", "rp", "rb", "bdi", "bdo", "div",
    ]
    /// A formula's elements (MathML), kept as they are: WebKit draws them.
    static let math: Set<String> = [
        "math", "semantics", "mrow", "mi", "mn", "mo", "ms", "mtext", "mspace", "msub", "msup", "msubsup", "mfrac",
        "msqrt", "mroot", "mstyle", "mpadded", "mphantom", "menclose", "merror", "mfenced", "mtable", "mtr", "mtd",
        "mlabeledtr", "munder", "mover", "munderover", "mmultiscripts", "mprescripts", "none",
    ]
    /// A formula's attributes that change how it's drawn.
    static let mathAttributes: Set<String> = [
        "display", "displaystyle", "scriptlevel", "mathvariant", "mathsize", "stretchy", "fence", "separator", "form",
        "lspace", "rspace", "largeop", "movablelimits", "symmetric", "minsize", "maxsize", "accent", "accentunder",
        "linethickness", "width", "height", "depth", "voffset", "notation", "columnalign", "rowalign", "columnspacing",
        "rowspacing", "columnlines", "rowlines", "frame", "open", "close", "separators", "align", "columnspan", "rowspan",
    ]
    /// A table that only lays out a formula and its number (a paper's equation).
    /// A short mark (a bullet, "1.", "(a)", "iv.") ahead of the paragraph it marks, and
    /// that paragraph's opening tags.
    static let ownMarker = HTMLText.regex(#"^\s*([^<\s][^<\n]{0,7}?)\s*((?:<(?:p|div)\b[^>]*>\s*)+)"#)

    static let equationTable = HTMLText.regex(#"(^|\s)(ltx_equation|ltx_eqn_table|ltx_equationgroup)(\s|$)"#)
    /// Elements kept as another: a heading under the copy's title, sections as blocks.
    static let renamed: [String: String] = [
        "h1": "h2", "section": "div", "article": "div", "main": "div", "center": "div", "address": "p",
        "details": "div", "summary": "p", "big": "strong", "tt": "code", "strike": "s",
    ]
    static let void: Set<String> = ["br", "hr", "img"]
    /// Hosts and paths of pixels that count visits, not pictures.
    static let trackers = HTMLText.regex(
        #"doubleclick\.net|google-analytics\.com|googletagmanager\.com|facebook\.com/tr|scorecardresearch\.com|quantserve\.com|chartbeat\.(com|net)|pixel\.|/pixel[/?.]|/beacon[/?.]|/track(ing)?[/?.]|\.gif\?|spacer\.gif|blank\.gif|1x1\."#
    )

    struct Writer {
        let base: URL
        /// The copy's own title: a first heading that only says it again isn't kept.
        let title: String?
        var html = ""
        var text = ""
        var images: [URL] = []
        var wroteHeading = false

        init(base: URL, title: String?) {
            self.base = base
            self.title = title.map(HTMLText.collapseWhitespace)
        }

        mutating func write(_ node: Node, preformatted: Bool = false) {
            if node.name == "#text" {
                let decoded = HTMLText.decodeEntities(node.text)
                let words = preformatted ? decoded : decoded.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                html += escape(words)
                text += words
                return
            }
            if node.name == "#root" || node.name == "body" || node.name == "html" {
                for child in node.children { write(child, preformatted: preformatted) }
                return
            }
            if node.name == "img" {
                writeImage(node)
                return
            }
            // The title said again at the top.
            if ["h1", "h2"].contains(node.name), !wroteHeading, let title,
               HTMLText.collapseWhitespace(HTMLText.decodeEntities(node.textContent)) == title {
                wroteHeading = true
                return
            }
            guard let name = ReaderHTML.renamed[node.name]
                ?? (ReaderHTML.kept.contains(node.name) || ReaderHTML.math.contains(node.name) ? node.name : nil)
            else {
                // Anything else (a span, a picture's frame, a font) gives its contents.
                for child in node.children { write(child, preformatted: preformatted) }
                return
            }
            if ["h2", "h3", "h4", "h5", "h6"].contains(name) { wroteHeading = true }
            var inner = Writer(base: base, title: title)
            inner.images = images
            inner.wroteHeading = wroteHeading
            for child in node.children { inner.write(child, preformatted: preformatted || name == "pre") }
            images = inner.images
            wroteHeading = inner.wroteHeading
            let isEmpty = inner.html.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            // A formula's empty parts hold its places (a space, a missing script).
            if isEmpty, !ReaderHTML.void.contains(name), !["td", "th"].contains(name), !ReaderHTML.math.contains(name) { return }
            let kept = attributes(of: node, as: name)
            html += "<\(name)\(kept)>"
            if !ReaderHTML.void.contains(name) {
                // A list item writing its own bullet or number ahead of its paragraph (arXiv's
                // "•", "1."): that mark goes into the paragraph, on its first line, as Safari shows it.
                let body = kept.contains("lw-plain") ? HTMLText.replacing(ReaderHTML.ownMarker, in: inner.html, with: "$2$1 ") : inner.html
                html += body + "</\(name)>"
            }
            if ["p", "div", "li", "h2", "h3", "h4", "h5", "h6", "blockquote", "pre", "tr", "dt", "dd", "figcaption", "br"].contains(name) {
                text += inner.text + "\n"
                if ["p", "div", "li", "blockquote", "pre", "tr", "dd", "figcaption"].contains(name) || name.hasPrefix("h") { html += "\n" }
            } else if name == "math" {
                // A formula on one line, as a highlight's words have it.
                text += MathLine.line(of: node)
            } else {
                text += inner.text + (["td", "th"].contains(name) ? " " : "")
            }
        }

        /// The attributes kept: a link's web address, a cell's span, a list's start,
        /// a time's date, and the language and direction of any element. A list item
        /// that writes its own number or bullet (arXiv's "1.") and turns the list's off
        /// keeps that, as `lw-plain`, so its number isn't shown twice.
        func attributes(of node: Node, as name: String) -> String {
            var kept: [(String, String)] = []
            let attributes = node.attributes
            if ReaderHTML.math.contains(name) {
                for (key, value) in attributes.sorted(by: { $0.key < $1.key }) where ReaderHTML.mathAttributes.contains(key) && value.count <= 40 {
                    kept.append((key, value))
                }
            }
            switch name {
            case "table":
                if ReaderHTML.matches(ReaderHTML.equationTable, attributes["class"] ?? "") { kept.append(("class", "lw-equation")) }
            case "a":
                if let href = attributes["href"], let url = link(href) { kept.append(("href", url)) }
            case "td", "th":
                for key in ["colspan", "rowspan"] {
                    if let value = attributes[key], let number = Int(value), number > 1, number < 100 { kept.append((key, String(number))) }
                }
            case "ol":
                if let value = attributes["start"], let number = Int(value) { kept.append(("start", String(number))) }
            case "li":
                if let style = attributes["style"]?.lowercased().filter({ !$0.isWhitespace }),
                   style.contains("list-style-type:none") || style.contains("list-style:none") {
                    kept.append(("class", "lw-plain"))
                }
            case "time":
                if let value = attributes["datetime"] { kept.append(("datetime", value)) }
            case "abbr":
                if let value = attributes["title"] { kept.append(("title", value)) }
            default:
                break
            }
            if let lang = attributes["lang"], lang.count <= 20 { kept.append(("lang", lang)) }
            if let dir = attributes["dir"]?.lowercased(), ["ltr", "rtl", "auto"].contains(dir) { kept.append(("dir", dir)) }
            return kept.map { " \($0.0)=\"\(escape($0.1, quotes: true))\"" }.joined()
        }

        /// A link that can be followed from the copy: on the web, or an e-mail address.
        func link(_ href: String) -> String? {
            let trimmed = HTMLText.decodeEntities(href).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#"), let url = URL(string: trimmed, relativeTo: base)?.absoluteURL,
                  let scheme = url.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme)
            else { return nil }
            return url.absoluteString
        }

        /// A picture, by the best address the page gives it (`pictureAddress`); not a
        /// tracking pixel, one written into the page, or a drawing (SVG) the page shows
        /// as small as an icon.
        mutating func writeImage(_ node: Node) {
            let attributes = node.attributes
            let width = attributes["width"].flatMap { Int($0) }
            let height = attributes["height"].flatMap { Int($0) }
            if let width, width <= 2 { return }
            if let height, height <= 2 { return }
            let url: URL
            if let drawn = ReaderHTML.drawnFigure(attributes) {
                // A chart the page drew, as Safari's page held it: a picture in itself.
                url = drawn
            } else {
                guard let address = ReaderHTML.pictureAddress(attributes),
                      let found = URL(string: address, relativeTo: base)?.absoluteURL,
                      let scheme = found.scheme?.lowercased(), ["http", "https"].contains(scheme),
                      !ReaderHTML.matches(ReaderHTML.trackers, found.absoluteString)
                else { return }
                url = found
            }
            if url.path().lowercased().hasSuffix(".svg"), min(width ?? .max, height ?? .max) < ReaderPicture.smallestDrawing { return }
            let index: Int
            if let known = images.firstIndex(of: url) {
                index = known
            } else {
                index = images.count
                images.append(url)
            }
            let alt = HTMLText.collapseWhitespace(HTMLText.decodeEntities(attributes["alt"] ?? ""))
            html += "<img data-lw-image=\"\(index)\" alt=\"\(escape(alt, quotes: true))\">"
        }

        func escape(_ text: String, quotes: Bool = false) -> String {
            var result = text.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
            if quotes { result = result.replacingOccurrences(of: "\"", with: "&quot;") }
            return result
        }
    }

    /// The largest picture in a `srcset` ("a.jpg 640w, b.jpg 1280w"), up to 2,000 pixels
    /// wide; or the sharpest ("2x").
    static func largest(inSet set: String?) -> String? {
        guard let set else { return nil }
        let candidates = set.split(separator: ",").compactMap { part -> (String, Double)? in
            let pieces = part.split(whereSeparator: \.isWhitespace)
            guard let address = pieces.first else { return nil }
            let size = pieces.dropFirst().first.map(String.init) ?? "1x"
            let value = Double(size.dropLast()) ?? 1
            return (String(address), size.hasSuffix("w") ? value : value * 1000)
        }
        let fitting = candidates.filter { $0.1 <= 2000 }
        return (fitting.max { $0.1 < $1.1 } ?? candidates.min { $0.1 < $1.1 })?.0
    }
}

// MARK: - A forgiving HTML tree

extension ReaderHTML {
    /// An element or a run of text, as a browser would build it from a page, near enough:
    /// tags left open are closed, stray end tags ignored.
    final class Node {
        let name: String
        var attributes: [String: String]
        var text: String
        var children: [Node] = []
        weak var parent: Node?

        init(name: String, attributes: [String: String] = [:], text: String = "") {
            self.name = name
            self.attributes = attributes
            self.text = text
        }

        func append(_ child: Node) {
            child.parent = self
            children.append(child)
        }

        /// Its text and its descendants', as raw as written.
        var textContent: String {
            if name == "#text" { return HTMLText.decodeEntities(text) }
            return children.map(\.textContent).joined(separator: name == "br" ? "\n" : "")
        }

        func first(where test: (Node) -> Bool) -> Node? {
            for child in children {
                if child.name != "#text", test(child) { return child }
                if let found = child.first(where: test) { return found }
            }
            return nil
        }

        func all(where test: (Node) -> Bool) -> [Node] {
            var found: [Node] = []
            for child in children where child.name != "#text" {
                if test(child) { found.append(child) }
                found += child.all(where: test)
            }
            return found
        }

        static let voidElements: Set<String> = [
            "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr",
        ]
        /// Read to their end tag without looking for tags inside.
        static let rawText: Set<String> = ["script", "style", "textarea", "title", "xmp", "noscript", "iframe", "template"]
        /// Elements that end an open paragraph.
        static let closesParagraph: Set<String> = [
            "address", "article", "aside", "blockquote", "details", "div", "dl", "fieldset", "figcaption", "figure", "footer",
            "form", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hr", "main", "nav", "ol", "p", "pre", "section", "table", "ul",
        ]

        static func parse(_ html: String) -> Node {
            let bytes = Array(html.utf8)
            let root = Node(name: "#root")
            var stack: [Node] = [root]
            var index = 0
            var textStart = 0

            func string(_ range: Range<Int>) -> String {
                String(decoding: bytes[range], as: UTF8.self)
            }
            func flushText(upTo end: Int) {
                if end > textStart, let parent = stack.last {
                    parent.append(Node(name: "#text", text: string(textStart..<end)))
                }
            }
            func isLetter(_ byte: UInt8) -> Bool {
                (byte >= 0x41 && byte <= 0x5A) || (byte >= 0x61 && byte <= 0x7A)
            }
            func isSpace(_ byte: UInt8) -> Bool {
                byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D || byte == 0x0C
            }
            /// Where `pattern` (lower case) next starts, ignoring case, at or after `from`.
            func find(_ pattern: [UInt8], from: Int) -> Int? {
                guard !pattern.isEmpty, bytes.count >= pattern.count else { return nil }
                var position = from
                while position <= bytes.count - pattern.count {
                    var matched = true
                    for offset in 0..<pattern.count {
                        var byte = bytes[position + offset]
                        if byte >= 0x41 && byte <= 0x5A { byte += 0x20 }
                        if byte != pattern[offset] {
                            matched = false
                            break
                        }
                    }
                    if matched { return position }
                    position += 1
                }
                return nil
            }
            func close(_ name: String) {
                guard let at = stack.lastIndex(where: { $0.name == name }), at > 0 else { return }
                stack.removeSubrange(at...)
            }
            func closeOpen(_ names: Set<String>, within scope: Set<String>) {
                for at in stride(from: stack.count - 1, to: 0, by: -1) {
                    let name = stack[at].name
                    if scope.contains(name) { return }
                    if names.contains(name) {
                        stack.removeSubrange(at...)
                        return
                    }
                }
            }

            while index < bytes.count {
                guard bytes[index] == 0x3C, index + 1 < bytes.count else {
                    index += 1
                    continue
                }
                let next = bytes[index + 1]
                if next == 0x21 {
                    // A comment, or a doctype.
                    flushText(upTo: index)
                    if index + 3 < bytes.count, bytes[index + 2] == 0x2D, bytes[index + 3] == 0x2D {
                        index = (find(Array("-->".utf8), from: index + 4).map { $0 + 3 }) ?? bytes.count
                    } else {
                        index = (find([0x3E], from: index + 2).map { $0 + 1 }) ?? bytes.count
                    }
                    textStart = index
                    continue
                }
                if next == 0x3F {
                    flushText(upTo: index)
                    index = (find([0x3E], from: index + 2).map { $0 + 1 }) ?? bytes.count
                    textStart = index
                    continue
                }
                let isEnd = next == 0x2F
                let nameStart = index + (isEnd ? 2 : 1)
                guard nameStart < bytes.count, isLetter(bytes[nameStart]) else {
                    index += 1
                    continue
                }
                flushText(upTo: index)
                var cursor = nameStart
                while cursor < bytes.count, !isSpace(bytes[cursor]), bytes[cursor] != 0x3E, bytes[cursor] != 0x2F {
                    cursor += 1
                }
                let name = string(nameStart..<cursor).lowercased()
                // Its attributes, to the tag's end (quotes may hold ">").
                var attributes: [String: String] = [:]
                var selfClosing = false
                while cursor < bytes.count {
                    while cursor < bytes.count, isSpace(bytes[cursor]) { cursor += 1 }
                    guard cursor < bytes.count else { break }
                    if bytes[cursor] == 0x3E {
                        cursor += 1
                        break
                    }
                    if bytes[cursor] == 0x2F {
                        selfClosing = true
                        cursor += 1
                        continue
                    }
                    let keyStart = cursor
                    while cursor < bytes.count, !isSpace(bytes[cursor]), bytes[cursor] != 0x3D, bytes[cursor] != 0x3E,
                          !(bytes[cursor] == 0x2F && cursor + 1 < bytes.count && bytes[cursor + 1] == 0x3E) {
                        cursor += 1
                    }
                    let key = string(keyStart..<cursor).lowercased()
                    while cursor < bytes.count, isSpace(bytes[cursor]) { cursor += 1 }
                    var value = ""
                    if cursor < bytes.count, bytes[cursor] == 0x3D {
                        cursor += 1
                        while cursor < bytes.count, isSpace(bytes[cursor]) { cursor += 1 }
                        if cursor < bytes.count, bytes[cursor] == 0x22 || bytes[cursor] == 0x27 {
                            let quote = bytes[cursor]
                            let valueStart = cursor + 1
                            var valueEnd = valueStart
                            while valueEnd < bytes.count, bytes[valueEnd] != quote { valueEnd += 1 }
                            value = string(valueStart..<valueEnd)
                            cursor = min(valueEnd + 1, bytes.count)
                        } else {
                            let valueStart = cursor
                            while cursor < bytes.count, !isSpace(bytes[cursor]), bytes[cursor] != 0x3E { cursor += 1 }
                            value = string(valueStart..<cursor)
                        }
                    }
                    if !key.isEmpty, attributes[key] == nil { attributes[key] = value }
                    if keyStart == cursor { cursor += 1 }
                }
                index = cursor
                textStart = index
                if isEnd {
                    close(name)
                    continue
                }
                // A new block ends the paragraph open before it; a list item, the one before it.
                if closesParagraph.contains(name) { closeOpen(["p"], within: ["button", "td", "th", "li", "blockquote", "div", "article", "section"]) }
                if name == "li" { closeOpen(["li"], within: ["ul", "ol"]) }
                if name == "dt" || name == "dd" { closeOpen(["dt", "dd"], within: ["dl"]) }
                if name == "tr" { closeOpen(["tr"], within: ["table", "thead", "tbody", "tfoot"]) }
                if name == "td" || name == "th" { closeOpen(["td", "th"], within: ["tr", "table"]) }
                if name == "option" { closeOpen(["option"], within: ["select"]) }
                let element = Node(name: name, attributes: attributes)
                stack.last?.append(element)
                if rawText.contains(name) {
                    let end = find(Array("</\(name)".utf8), from: index) ?? bytes.count
                    if end > index { element.append(Node(name: "#text", text: string(index..<end))) }
                    index = (find([0x3E], from: end).map { $0 + 1 }) ?? bytes.count
                    textStart = index
                    continue
                }
                if !selfClosing, !voidElements.contains(name) { stack.append(element) }
            }
            flushText(upTo: bytes.count)
            return root
        }
    }
}

// MARK: - The copy's page

extension ReaderHTML {
    /// A picture the copy keeps: its file in `images/`, and its size.
    public struct KeptImage: Sendable, Equatable {
        public var fileName: String
        public var width: Int
        public var height: Int

        public init(fileName: String, width: Int, height: Int) {
            self.fileName = fileName
            self.width = width
            self.height = height
        }
    }

    /// The copy's page (`index.html`): its title, site, byline and date above the article.
    /// `images` are the pictures kept, by their place in `article.images`; one not kept
    /// is left out.
    public static func document(
        for article: ReaderArticle, title: String, byline: String?, siteName: String?, published: Date?,
        sourceURL: URL, images: [Int: KeptImage]
    ) -> String {
        func escape(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        let body = HTMLText.matches(imagePlaceholder, in: article.html).reduce(into: article.html) { html, match in
            guard let whole = match[0], let index = match[1].flatMap({ Int($0) }) else { return }
            let replacement = images[index].map { image in
                "<img src=\"\(ReadingCopy.imagesName)/\(escape(image.fileName))\" width=\"\(image.width)\" height=\"\(image.height)\" alt=\"\(match[2] ?? "")\" loading=\"lazy\">"
            } ?? ""
            if let range = html.range(of: whole) { html.replaceSubrange(range, with: replacement) }
        }
        var details: [String] = []
        if let byline = byline.map(HTMLText.collapseWhitespace), !byline.isEmpty { details.append(escape(byline)) }
        if let published {
            let iso = published.formatted(.iso8601.year().month().day())
            details.append("<time datetime=\"\(iso)\">\(escape(published.formatted(date: .long, time: .omitted)))</time>")
        }
        let language = article.language.map { " lang=\"\(escape($0))\"" } ?? ""
        let direction = article.isRightToLeft ? " dir=\"rtl\"" : ""
        let site = siteName.map { "<p class=\"lw-site\"><a href=\"\(escape(sourceURL.absoluteString))\">\(escape($0))</a></p>" } ?? ""
        let bylineLine = details.isEmpty ? "" : "<p class=\"lw-byline\">\(details.joined(separator: " · "))</p>"
        return """
        <!DOCTYPE html>
        <html\(language)\(direction)>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <meta name="referrer" content="no-referrer">
        <title>\(escape(title))</title>
        <style>\(baseStyle)</style>
        </head>
        <body>
        <article class="lw-article">
        <header class="lw-header">
        \(site)
        <h1 class="lw-title">\(escape(title))</h1>
        \(bylineLine)
        </header>
        <div class="lw-body">
        \(body)
        </div>
        </article>
        </body>
        </html>

        """
    }

    static let imagePlaceholder = HTMLText.regex(#"<img data-lw-image="(\d+)" alt="([^"]*)">"#)

    /// Enough style to read the copy on its own; the Reader adds the person's type,
    /// theme and width over it.
    static let baseStyle = """
    :root{color-scheme:light dark}\
    body{margin:0;padding:24px 20px 64px;font:19px/1.6 -apple-system,system-ui,sans-serif;-webkit-text-size-adjust:100%;overflow-wrap:break-word}\
    .lw-article{max-width:36em;margin:0 auto}\
    .lw-site{margin:0 0 .4em;font-size:.8em;text-transform:uppercase;letter-spacing:.04em;opacity:.7}\
    .lw-site a{color:inherit;text-decoration:none}\
    .lw-title{font-size:1.6em;line-height:1.25;margin:0 0 .4em}\
    .lw-byline{margin:0 0 2em;font-size:.85em;opacity:.7}\
    img{max-width:100%;height:auto;display:block;margin:1em auto;border-radius:4px}\
    figure{margin:1.5em 0}figcaption{font-size:.85em;opacity:.7;text-align:center}\
    pre{overflow-x:auto;white-space:pre-wrap;font-size:.85em}code{font-size:.9em}\
    blockquote{margin:1em 0;padding-left:1em;border-left:3px solid rgba(128,128,128,.4)}\
    table{border-collapse:collapse;display:block;overflow-x:auto;font-size:.9em}td,th{border:1px solid rgba(128,128,128,.3);padding:.3em .5em}\
    table.lw-equation{display:block;overflow-x:auto;font-size:1em;margin:.8em 0}table.lw-equation td{border:0;padding:0 .3em}\
    math{font-size:1.05em}math[display=block]{display:block;overflow-x:auto;overflow-y:hidden;margin:.6em 0}\
    a{color:#0a64d8}@media (prefers-color-scheme:dark){a{color:#5aa5ff}}
    """
}

// MARK: - Pictures made smaller

/// A copy's picture, at most 1,600 pixels on its long side: a JPEG, or a PNG where it
/// has see-through parts. A small JPEG or PNG is kept as it came.
public enum ReaderPicture {
    public static let maxPixelSize = 1600

    public struct Made: Sendable {
        public var data: Data
        public var fileExtension: String
        public var width: Int
        public var height: Int
    }

    /// A drawing smaller than this on either side is an icon, not a figure.
    public static let smallestDrawing = 64
    /// The most a drawing may be: a figure's, not a page's worth of data.
    public static let maxDrawingBytes = 3_000_000

    /// A drawing (SVG), kept as it came: the Reader shows it as a picture, which draws
    /// it alone, with no scripts and nothing loaded from elsewhere. Its size from its
    /// `width` and `height`, else its `viewBox`; nil for one without a size, or an icon.
    public static func drawing(from data: Data) -> Made? {
        guard data.count <= maxDrawingBytes, let text = String(data: data, encoding: .utf8),
              let tag = text.firstMatch(of: /(?is)<svg\b[^>]*>/)?.output
        else { return nil }
        let opening = String(tag)
        // A size in pixels ("640", "640px") or points ("457.2pt", as LaTeX's drawings
        // have it); not a share of the page ("100%").
        func sized(_ match: (number: Substring, unit: Substring?)?) -> Double? {
            guard let match, let value = Double(match.number), value > 0 else { return nil }
            return match.unit?.lowercased() == "pt" ? value * 4 / 3 : value
        }
        var width = sized(opening.firstMatch(of: /(?i)\swidth\s*=\s*["']\s*([0-9.]+)\s*(px|pt)?\s*["']/).map { (number: $0.output.1, unit: $0.output.2) })
        var height = sized(opening.firstMatch(of: /(?i)\sheight\s*=\s*["']\s*([0-9.]+)\s*(px|pt)?\s*["']/).map { (number: $0.output.1, unit: $0.output.2) })
        if width == nil || height == nil,
           let box = opening.firstMatch(of: /(?i)\sviewBox\s*=\s*["']\s*[-0-9.]+[\s,]+[-0-9.]+[\s,]+([0-9.]+)[\s,]+([0-9.]+)\s*["']/),
           let boxWidth = Double(box.output.1), let boxHeight = Double(box.output.2), boxWidth > 0, boxHeight > 0 {
            if let known = width { height = known * boxHeight / boxWidth }
            else if let known = height { width = known * boxWidth / boxHeight }
            else { (width, height) = (boxWidth, boxHeight) }
        }
        guard let width, let height, min(width, height) >= Double(smallestDrawing) else { return nil }
        return Made(data: data, fileExtension: "svg", width: Int(width.rounded()), height: Int(height.rounded()))
    }

    /// Whether these bytes are a drawing (SVG) rather than a picture.
    public static func isDrawing(_ data: Data, mimeType: String?) -> Bool {
        if mimeType?.contains("svg") == true { return true }
        let head = String(decoding: data.prefix(512), as: UTF8.self).lowercased()
        return head.contains("<svg") || (head.contains("<?xml") && head.contains("svg"))
    }

    public static func make(from data: Data, maxPixelSize: Int = maxPixelSize) -> Made? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 2, height > 2
        else { return nil }
        let type = CGImageSourceGetType(source).flatMap { UTType($0 as String) }
        let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
        // Small, upright and already a JPEG or a PNG: as it came.
        if max(width, height) <= maxPixelSize, orientation == 1, let type, type.conforms(to: .jpeg) || type.conforms(to: .png) {
            return Made(data: data, fileExtension: type.conforms(to: .png) ? "png" : "jpg", width: width, height: height)
        }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: min(maxPixelSize, max(width, height)),
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        let hasAlpha = [.first, .last, .premultipliedFirst, .premultipliedLast].contains(image.alphaInfo)
        let output = NSMutableData()
        let outputType = hasAlpha ? UTType.png : UTType.jpeg
        guard let destination = CGImageDestinationCreateWithData(output as CFMutableData, outputType.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, hasAlpha ? nil : [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return Made(data: output as Data, fileExtension: hasAlpha ? "png" : "jpg", width: image.width, height: image.height)
    }
}
