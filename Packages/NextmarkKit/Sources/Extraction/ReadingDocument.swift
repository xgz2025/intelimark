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

/// A book scan's text, ready to export (§3.2): its paragraphs (`PageTextLayout`), what
/// its title page says, and the person's highlights. The words a person reads are
/// given already in their language by the app, so the exporters set them as they are.
public struct ReadingDocument: Sendable, Equatable {
    /// The document's title: "Thinking, Fast and Slow — pp. 42–45".
    public var title: String
    public var book: String
    public var author: String?
    /// Under the book: "Pages 42–45 · Scanned 5 Dec 2026".
    public var subtitle: String
    /// The PDF's subject: "Text of pages 42–45, scanned 5 December 2026".
    public var subject: String
    /// The PDF's keywords: the book, its author, its group.
    public var keywords: [String]
    /// The person's note on the scan.
    public var note: String?
    public var text: LaidOutText
    /// The book's pages' labels ("p. 43"), by the scan's page (from 0); a page with no
    /// number read has none.
    public var pageLabels: [Int: String]
    /// The person's highlights on the scan, their words.
    public var highlights: [String]
    /// Over the list of highlights: "Your highlights".
    public var highlightsTitle: String

    public init(
        title: String, book: String, author: String? = nil, subtitle: String, subject: String, keywords: [String] = [],
        note: String? = nil, text: LaidOutText, pageLabels: [Int: String] = [:], highlights: [String] = [],
        highlightsTitle: String = "Your highlights"
    ) {
        self.title = title
        self.book = book
        self.author = author
        self.subtitle = subtitle
        self.subject = subject
        self.keywords = keywords
        self.note = note
        self.text = text
        self.pageLabels = pageLabels
        self.highlights = highlights
        self.highlightsTitle = highlightsTitle
    }

    /// Where a highlight's words are: the paragraph, and how many characters into it;
    /// nil where the text doesn't have them (read differently since).
    public func place(of quote: String) -> (paragraph: Int, offset: Int)? {
        let quote = Self.collapsed(quote)
        guard !quote.isEmpty else { return nil }
        for (index, paragraph) in text.paragraphs.enumerated() {
            if let range = paragraph.text.range(of: quote, options: [.caseInsensitive, .diacriticInsensitive]) {
                return (index, paragraph.text.distance(from: paragraph.text.startIndex, to: range.lowerBound))
            }
        }
        return nil
    }

    /// The label of the book's page a place in the text is on ("p. 43"), if known.
    public func pageLabel(atParagraph paragraph: Int, offset: Int) -> String? {
        var page: Int?
        for (index, candidate) in text.paragraphs.enumerated() where index <= paragraph {
            for start in candidate.pageStarts where index < paragraph || start.offset <= offset {
                page = start.page
            }
        }
        return page.flatMap { pageLabels[$0] }
    }

    /// A highlight's page label, if its words are in the text and its page has a number.
    public func pageLabel(ofQuote quote: String) -> String? {
        place(of: quote).flatMap { pageLabel(atParagraph: $0.paragraph, offset: $0.offset) }
    }

    static func collapsed(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

/// The scan's text as Markdown (§3.2): the book as its title, the author and the pages
/// under it, the note as a quote, headings as headings, each of the book's pages marked
/// where it begins ("[p. 43]"), and the highlights listed at the end.
public enum ReadingMarkdown {
    public static func markdown(of document: ReadingDocument) -> String {
        var blocks: [String] = ["# " + escapedInline(document.book)]
        if let author = document.author, !author.isEmpty { blocks.append("*" + escapedInline(author) + "*") }
        blocks.append(escapedInline(document.subtitle))
        if let note = document.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            blocks.append(note.split(separator: "\n", omittingEmptySubsequences: false).map { "> " + $0 }.joined(separator: "\n"))
        }
        for paragraph in document.text.paragraphs {
            var text = paragraph.text
            // From the last, so earlier offsets still hold.
            for start in paragraph.pageStarts.reversed() {
                guard let label = document.pageLabels[start.page] else { continue }
                text = marking(text, at: start.offset, with: "[\(label)]")
            }
            blocks.append(paragraph.isHeading ? "## " + text : escapedBlock(text))
        }
        if !document.highlights.isEmpty {
            blocks.append("## " + document.highlightsTitle)
            blocks.append(document.highlights.map { quote in
                let words = ReadingDocument.collapsed(quote)
                return "- “\(words)”" + (document.pageLabel(ofQuote: quote).map { " — \($0)" } ?? "")
            }.joined(separator: "\n"))
        }
        return blocks.joined(separator: "\n\n") + "\n"
    }

    /// A page's mark put into a paragraph where the page begins: before the word it begins
    /// with, or after the word it begins inside (a word split over the page's turn);
    /// between Chinese or Japanese characters, right there.
    static func marking(_ text: String, at offset: Int, with mark: String) -> String {
        guard offset > 0 else { return mark + " " + text }
        guard offset < text.count else { return text + " " + mark }
        let index = text.index(text.startIndex, offsetBy: offset)
        let before = text[text.index(before: index)]
        if PageTextLayout.isCJK(before) || PageTextLayout.isCJK(text[index]) {
            return String(text[..<index]) + mark + String(text[index...])
        }
        if before.isWhitespace { return String(text[..<index]) + mark + " " + String(text[index...]) }
        // Inside a word: after it.
        let end = text[index...].firstIndex(where: \.isWhitespace) ?? text.endIndex
        return String(text[..<end]) + " " + mark + String(text[end...])
    }

    /// A paragraph that would read as Markdown's own (a heading, a quote, a list's item)
    /// kept as words.
    static func escapedBlock(_ text: String) -> String {
        if text.firstMatch(of: #/^[#>+*-]/#) != nil { return "\\" + text }
        // "1. " as a sentence's start, not a numbered list: the point escaped.
        if let match = text.firstMatch(of: #/^(\d+)([.)])/#) {
            return String(match.output.1) + "\\" + String(match.output.2) + String(text[match.range.upperBound...])
        }
        return text
    }

    static func escapedInline(_ text: String) -> String {
        text.replacing("*", with: "\\*").replacing("_", with: "\\_")
    }
}
