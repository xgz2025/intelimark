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

/// A book scan's text as it reads (§3.1 B5, B6): its lines joined into paragraphs, a
/// paragraph running on from one page to the next; a word split by a hyphen at a line's
/// end made whole again; Chinese and Japanese lines joined without a space; and the
/// page's furniture left out (its running head, repeated page after page, and its
/// number). What search, the item's text and the Understand stage read.
public enum PageTextLayout {
    /// The scan's text, a blank line between paragraphs; nil where no page has words.
    /// `knownWords`: the joined forms of words split at a line's end that the device's
    /// dictionary knows (`splitWords(in:)`, checked); without it, a hyphen is dropped
    /// unless the scan has the same word hyphenated within a line.
    public static func text(of transcript: BookTranscript, knownWords: Set<String>? = nil) -> String? {
        let text = layout(of: transcript, knownWords: knownWords).text
        return text.isEmpty ? nil : text
    }

    /// The scan's text in paragraphs, each marked as a heading or not, with where each of
    /// the book's pages begins: what an export of it sets (`ReadingPDF`, `ReadingMarkdown`).
    public static func layout(of transcript: BookTranscript, knownWords: Set<String>? = nil) -> LaidOutText {
        let pages = transcript.pages.map { page in
            (number: page.number, lines: page.text.map(Self.trimmed).filter { !$0.isEmpty }, merged: Self.isMerged(page))
        }
        let heads = runningHeads(pages.map { $0.lines })
        let hyphenated = hyphenatedWords(in: pages.flatMap { $0.lines })
        let dropsHyphen: (Substring, Substring) -> Bool = { first, second in
            if let knownWords { return knownWords.contains((first + second).lowercased()) }
            return !hyphenated.contains("\(first)-\(second)".lowercased())
        }

        var paragraphs: [LaidOutText.Paragraph] = []
        var current = LaidOutText.Paragraph(text: "")
        var lineCount = 0
        var previous: (line: String, typical: Double?, merged: Bool)?
        func finish() {
            guard !current.text.isEmpty else { return }
            // A line alone, short and not a sentence: a chapter's or a section's title.
            if lineCount == 1, !endsSentence(current.text), let previous {
                current.isHeading = previous.merged
                    ? current.text.count <= 40
                    : previous.typical.map { Double(current.text.count) < $0 * 0.5 } ?? false
            }
            paragraphs.append(current)
            current = LaidOutText.Paragraph(text: "")
            lineCount = 0
        }
        for (pageIndex, page) in pages.enumerated() {
            let lines = body(of: page.lines, number: page.number, heads: heads)
                .map(Self.collapsingSpaces)
                .map { page.merged ? Self.joiningSplitWords(in: $0, dropsHyphen: dropsHyphen) : $0 }
                .filter { !$0.isEmpty }
            let typical = typicalLength(of: lines)
            for (index, line) in lines.enumerated() {
                if let before = previous, !current.text.isEmpty,
                   breaks(after: before.line, before: line, typical: before.typical, merged: before.merged, newPage: index == 0) {
                    finish()
                }
                current.text = current.text.isEmpty ? line : join(current.text, line, dropsHyphen: dropsHyphen)
                lineCount += 1
                // Where the book's page begins: every join leaves the line at the end.
                if index == 0 {
                    current.pageStarts.append(.init(offset: current.text.count - line.count, page: pageIndex, number: page.number))
                }
                previous = (line, typical, page.merged)
            }
        }
        finish()
        return LaidOutText(paragraphs: paragraphs)
    }

    /// The words split by a hyphen at a line's end (or, in a reading that ran lines
    /// together, "infor- mation" within one), joined and in small letters: the ones to
    /// look up in the device's dictionary.
    public static func splitWords(in transcript: BookTranscript) -> Set<String> {
        let lines = transcript.pages.flatMap { $0.text.map(Self.trimmed).filter { !$0.isEmpty } }
        var words = Set<String>()
        for (line, next) in zip(lines, lines.dropFirst()) {
            if let halves = split(line, next), halves.1.first?.isLowercase == true {
                words.insert((halves.0 + halves.1).lowercased())
            }
        }
        for line in lines {
            for match in line.matches(of: Self.splitWithin) {
                words.insert((match.output.1 + match.output.2).lowercased())
            }
        }
        return words
    }

    // MARK: Furniture

    /// A page's lines without its running head and its number, at its head or foot.
    static func body(of lines: [String], number: String?, heads: Set<String>) -> [String] {
        var lines = lines
        for _ in 0..<2 {
            guard let first = lines.first, isFurniture(first, number: number, heads: heads) else { break }
            lines.removeFirst()
        }
        for _ in 0..<2 {
            guard let last = lines.last, isFurniture(last, number: number, heads: heads) else { break }
            lines.removeLast()
        }
        return lines
    }

    static func isFurniture(_ line: String, number: String?, heads: Set<String>) -> Bool {
        if heads.contains(headKey(line)) { return true }
        // The page's number, alone or with its running head ("42  THINKING, FAST AND SLOW").
        if let number, BookPage.pageNumber(in: [line]) == number { return true }
        return false
    }

    /// A page's first and last lines that are the same on two pages or more, their
    /// numbers aside: a book's running heads (its title on one side, the chapter's on
    /// the other). One page alone can't tell.
    static func runningHeads(_ pages: [[String]]) -> Set<String> {
        guard pages.count >= 2 else { return [] }
        var counts: [String: Int] = [:]
        for lines in pages {
            let edges = Set([lines.first, lines.last].compactMap { $0 }.map(headKey).filter { $0.count >= 3 })
            for key in edges { counts[key, default: 0] += 1 }
        }
        return Set(counts.filter { $0.value >= 2 }.keys)
    }

    /// A line as a running head is known by: in small letters, without its numbers
    /// (arabic or roman at either end) and the rules around them.
    static func headKey(_ line: String) -> String {
        var words = line.lowercased()
            .filter { !$0.isNumber }
            .split { $0.isWhitespace || "—–-·•|".contains($0) }
            .map(String.init)
        while let first = words.first, first.allSatisfy({ "ivxlc".contains($0) }) { words.removeFirst() }
        while let last = words.last, last.allSatisfy({ "ivxlc".contains($0) }) { words.removeLast() }
        return words.joined(separator: " ")
    }

    // MARK: Paragraphs

    /// Whether a page's reading ran its printed lines together (Live Text reads a
    /// paragraph as one line): far fewer lines of words than printed lines. Then each
    /// line of words is a paragraph.
    static func isMerged(_ page: BookTranscript.Page) -> Bool {
        !page.lines.isEmpty && page.text.count * 10 < page.lines.count * 7
    }

    /// A line's usual length on its page: three quarters of its lines are no longer.
    static func typicalLength(of lines: [String]) -> Double? {
        guard lines.count >= 3 else { return nil }
        let lengths = lines.map(\.count).sorted()
        return Double(lengths[Int(Double(lengths.count - 1) * 0.75)])
    }

    /// Whether a new paragraph starts between two lines: after a sentence's end on a line
    /// that ends short (a paragraph's last line), after a short line that's a heading,
    /// before a list's item. Over a page's turn, a paragraph runs on unless the page
    /// ended a sentence on a short line.
    static func breaks(after line: String, before next: String, typical: Double?, merged: Bool, newPage: Bool) -> Bool {
        let ended = endsSentence(line)
        if merged { return newPage ? ended : true }
        let ratio = isCJK(line.last) ? 0.9 : 0.8
        let short = typical.map { Double(line.count) < $0 * ratio } ?? true
        if newPage { return ended && short }
        if ended && short { return true }
        if next.firstMatch(of: #/^(?:[•·▪◦*]|[-–—]\s|\d{1,2}[.)]\s|[（(]\d{1,2}[)）])/#) != nil { return true }
        // A heading: much shorter than the page's lines, not broken off mid-phrase.
        if let typical, Double(line.count) < typical * 0.5, let last = line.last, !"-‐,，、;；".contains(last) { return true }
        return false
    }

    /// A sentence's end, a closing quote or bracket after it aside.
    static func endsSentence(_ line: String) -> Bool {
        var line = Substring(line)
        while let last = line.last, "\"'”’»」』)）]".contains(last) { line = line.dropLast() }
        guard let last = line.last else { return false }
        return ".!?…:。！？：".contains(last)
    }

    /// Two lines as one: a word split by a hyphen made whole (or kept hyphenated, as
    /// "well-known" is), Chinese or Japanese run together, anything else with a space.
    static func join(_ text: String, _ next: String, dropsHyphen: (Substring, Substring) -> Bool) -> String {
        guard let last = text.last, let first = next.first else { return text + next }
        // A soft hyphen is only ever a line's break.
        if last == "\u{00AD}" { return String(text.dropLast()) + next }
        if let halves = split(text, next) {
            return first.isLowercase && dropsHyphen(halves.0, halves.1) ? String(text.dropLast()) + next : text + next
        }
        if isCJK(last) || isCJK(first) { return text + next }
        return text + " " + next
    }

    /// The two halves of a word split by a hyphen at the end of `line`: the letters
    /// before the hyphen, and those starting `next`; nil when it isn't one.
    static func split(_ line: String, _ next: String) -> (Substring, Substring)? {
        guard let last = line.last, last == "-" || last == "‐" else { return nil }
        let before = line.dropLast()
        let start = before.reversed().prefix(while: \.isLetter)
        let end = next.prefix(while: \.isLetter)
        guard !start.isEmpty, !end.isEmpty else { return nil }
        return (before.suffix(start.count), end)
    }

    /// "infor- mation" within a line, as a reading that ran lines together leaves it.
    static var splitWithin: Regex<(Substring, Substring, Substring)> { #/(\p{L}+)[-‐] +(\p{Ll}\p{L}*)/# }

    static func joiningSplitWords(in line: String, dropsHyphen: (Substring, Substring) -> Bool) -> String {
        line.replacing(splitWithin) { match in
            dropsHyphen(match.output.1, match.output.2) ? match.output.1 + match.output.2 : match.output.1 + "-" + match.output.2
        }
    }

    /// Words with a hyphen within a line ("well-known"), in small letters: kept so where
    /// the same word is split at a line's end.
    static func hyphenatedWords(in lines: [String]) -> Set<String> {
        Set(lines.flatMap { line in
            line.matches(of: #/(\p{L}+)-(\p{L}+)/#).map { "\($0.output.1)-\($0.output.2)".lowercased() }
        })
    }

    static func trimmed(_ line: String) -> String {
        line.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func collapsingSpaces(_ text: String) -> String {
        text.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    /// Chinese characters, Japanese kana and their punctuation: lines of them join
    /// without a space. Korean is written with spaces, so isn't among them.
    static func isCJK(_ character: Character?) -> Bool {
        guard let scalar = character?.unicodeScalars.first?.value else { return false }
        return (0x3000...0x30FF).contains(scalar) || (0x3400...0x4DBF).contains(scalar) || (0x4E00...0x9FFF).contains(scalar)
            || (0xF900...0xFAFF).contains(scalar) || (0xFF00...0xFFEF).contains(scalar)
    }
}

/// A book scan's text laid out (`PageTextLayout.layout(of:)`): its paragraphs in order.
public struct LaidOutText: Sendable, Equatable {
    public struct Paragraph: Sendable, Equatable {
        public var text: String
        /// A chapter's or a section's title: a short line standing alone.
        public var isHeading: Bool
        /// Where each of the book's pages begins in it.
        public var pageStarts: [PageStart]

        public init(text: String, isHeading: Bool = false, pageStarts: [PageStart] = []) {
            self.text = text
            self.isHeading = isHeading
            self.pageStarts = pageStarts
        }
    }

    /// The start of one of the book's pages: how many characters into its paragraph,
    /// which of the scan's pages it is (from 0), and the number printed on it, if read.
    public struct PageStart: Sendable, Equatable {
        public var offset: Int
        public var page: Int
        public var number: String?

        public init(offset: Int, page: Int, number: String?) {
            self.offset = offset
            self.page = page
            self.number = number
        }
    }

    public var paragraphs: [Paragraph]

    public init(paragraphs: [Paragraph]) {
        self.paragraphs = paragraphs
    }

    /// The paragraphs, a blank line between them.
    public var text: String {
        paragraphs.map(\.text).joined(separator: "\n\n")
    }
}
