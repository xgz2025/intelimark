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

/// Builds URL text fragments (`#:~:text=`) so opening a saved highlight scrolls
/// Safari straight to it. https://wicg.github.io/scroll-to-text-fragment/
public enum TextFragment {
    /// Quotes longer than this many words are encoded as `start,end` instead of in full.
    static let maxInlineWords = 8
    static let edgeWords = 4
    static let contextWords = 3

    /// The page scrolled to the quote. A quote with a formula in it is looked for by plain
    /// words of its own, or just before it, instead (`standIn`): nil when it has none.
    public static func url(for pageURL: URL, quote: TextQuote) -> URL? {
        guard let parts = parts(for: quote) ?? standIn(for: quote).flatMap(parts(for:)) else { return nil }
        return URL(string: page(pageURL) + separator(pageURL) + parts.joined(separator: ","))
    }

    /// One link to several quotes on a page: Safari scrolls to the first and marks the
    /// others. Safari looks for every one before it shows the page, through the whole page
    /// for one it can't find, so the link names at most `maxQuotes`, in under `limit`
    /// characters, the last left out first: the Safari extension draws all of them in
    /// their colours anyway. A first quote with nothing to look for opens the page at its
    /// top rather than at another highlight.
    public static func url(for pageURL: URL, quotes: [TextQuote], limit: Int = 4_000) -> URL? {
        guard let first = quotes.first else { return nil }
        guard let opening = url(for: pageURL, quote: first)?.absoluteString else { return withoutDirective(pageURL) }
        var link = opening
        var count = 1
        for quote in quotes.dropFirst() where count < maxQuotes {
            guard let single = url(for: pageURL, quote: quote)?.absoluteString, let directive = single.range(of: ":~:text=") else {
                continue
            }
            let longer = link + "&text=" + single[directive.upperBound...]
            if longer.count > limit { break }
            link = longer
            count += 1
        }
        return URL(string: link)
    }

    /// The most quotes one link names.
    static let maxQuotes = 5

    /// The address without any text directive in it: where a quote has nothing to look
    /// for, the page as it is, never an older link's directive (a formula's, slow to search).
    public static func withoutDirective(_ pageURL: URL) -> URL {
        var base = page(pageURL)
        if base.hasSuffix("#") { base.removeLast() }       // "…#:~:text=…" leaves a bare "#"
        return URL(string: base) ?? pageURL
    }

    /// The address without any text directive already in it.
    private static func page(_ pageURL: URL) -> String {
        let base = pageURL.absoluteString
        guard let range = base.range(of: ":~:") else { return base }
        return String(base[..<range.lowerBound])
    }

    private static func separator(_ pageURL: URL) -> String {
        page(pageURL).contains("#") ? ":~:text=" : "#:~:text="
    }

    /// The fragment's terms for a quote Safari can find quickly: plain words, each term
    /// more than one character. Nil for a formula (a page draws it as MathML, which
    /// find-in-page doesn't match as written) or a single letter: Safari would compare
    /// every place on the page that might start it, which on a long paper takes minutes.
    private static func parts(for quote: TextQuote) -> [String]? {
        let words = normalizedWords(quote.exact)
        guard !words.isEmpty, !HighlightText.hasFormula(quote.exact) else { return nil }
        let cleaned = TextQuote(exact: quote.exact, prefix: plainContext(quote.prefix, atEnd: true), suffix: plainContext(quote.suffix, atEnd: false))

        let blocks = cleaned.exact.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let parts = blocks.count > 1 ? acrossBlocks(cleaned, blocks: blocks)
            : isUnspaced(cleaned.exact) ? unspacedParts(cleaned) : spacedParts(cleaned, words: words)
        let terms = parts.filter { !$0.hasPrefix("-") && !$0.hasSuffix("-") }
        guard !terms.isEmpty, terms.allSatisfy({ ($0.removingPercentEncoding ?? $0).count > 1 }) else { return nil }
        return parts
    }

    /// The words around a quote, as they are; with a formula in them, only the plain words
    /// next to the quote (nil if those are too few to tell).
    private static func plainContext(_ context: String?, atEnd: Bool) -> String? {
        guard let context, HighlightText.hasFormula(context) else { return context }
        let words = normalizedWords(context)
        let plain = atEnd ? Array(words.reversed().prefix(while: isPlainWord).reversed()) : Array(words.prefix(while: isPlainWord))
        let kept = (atEnd ? plain.suffix(contextWords) : plain.prefix(contextWords)).joined(separator: " ")
        return kept.count >= 3 ? kept : nil
    }

    /// For a quote Safari can't look for (a formula in it): the longest run of plain words
    /// in one of its lines, else the plain words just before it, so the page still opens
    /// beside the formula. Around a run that starts or ends the quote go the quote's own
    /// plain context words.
    static func standIn(for quote: TextQuote) -> TextQuote? {
        let lines = quote.exact.components(separatedBy: .newlines)
        let firstLine = lines.firstIndex { !normalizedWords($0).isEmpty }
        let lastLine = lines.lastIndex { !normalizedWords($0).isEmpty }
        var best: (text: String, atStart: Bool, atEnd: Bool)?
        func consider(_ text: String, atStart: Bool, atEnd: Bool) {
            if text.count > (best?.text.count ?? 0) { best = (text, atStart, atEnd) }
        }
        for (index, line) in lines.enumerated() {
            if isUnspaced(line) {
                for segment in plainSegments(line) where segment.count >= 4 {
                    consider(segment, atStart: false, atEnd: false)
                }
                continue
            }
            let words = normalizedWords(line)
            var start = 0
            while start < words.count {
                guard isPlainWord(words[start]) else { start += 1; continue }
                var end = start
                while end < words.count, isPlainWord(words[end]) { end += 1 }
                if end - start >= 3 {
                    let run = words[start..<min(end, start + maxInlineWords)]
                    let isFirst = index == firstLine && start == 0
                    let isLast = index == lastLine && end == words.count && run.count == end - start
                    consider(run.joined(separator: " "), atStart: isFirst, atEnd: isLast)
                }
                start = end
            }
        }
        if let best {
            return TextQuote(
                exact: best.text,
                prefix: best.atStart ? plainContext(quote.prefix, atEnd: true) : nil,
                suffix: best.atEnd ? plainContext(quote.suffix, atEnd: false) : nil
            )
        }
        // Nothing plain in it: the words just before it.
        guard let prefix = quote.prefix else { return nil }
        let before = prefix.components(separatedBy: .newlines).last ?? prefix
        if isUnspaced(before) {
            guard let segment = plainSegments(before).last, segment.count >= 4,
                  before.trimmingCharacters(in: .whitespaces).hasSuffix(segment)
            else { return nil }
            return TextQuote(exact: segment)
        }
        let words = normalizedWords(before)
        let plain = words.reversed().prefix(while: isPlainWord).reversed()
        guard plain.count >= 3 else { return nil }
        return TextQuote(exact: plain.suffix(6).joined(separator: " "))
    }

    /// A word Safari finds as written: a letter in it, no formula's characters, and not a
    /// single letter (a variable, in a paper) other than "a", "A" or "I".
    static func isPlainWord(_ word: String) -> Bool {
        guard word.contains(where: \.isLetter), !HighlightText.hasFormula(word),
              !word.contains(where: { "=+^_{}<>|\\".contains($0) })
        else { return false }
        return word.count > 1 || word == "a" || word == "A" || word == "I"
    }

    /// Chinese or Japanese between punctuation and formula characters.
    private static func plainSegments(_ line: String) -> [String] {
        var segments: [String] = []
        var current = ""
        for character in line {
            let isFormula = character.unicodeScalars.contains(where: HighlightText.isFormulaScalar)
                || "=+^_{}<>|".contains(character)
            if isFormula || isClauseBreak(character) {
                if !current.isEmpty { segments.append(current) }
                current = ""
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { segments.append(current) }
        return segments
    }

    /// Words apart: the quote, or its first and last words, with the words around it.
    private static func spacedParts(_ quote: TextQuote, words: [String]) -> [String] {
        var parts: [String] = []
        if let prefix = quote.prefix.map(normalizedWords), !prefix.isEmpty {
            parts.append(encode(prefix.suffix(contextWords).joined(separator: " ")) + "-")
        }
        if words.count > maxInlineWords {
            parts.append(encode(words.prefix(edgeWords).joined(separator: " ")))
            parts.append(encode(words.suffix(edgeWords).joined(separator: " ")))
        } else {
            parts.append(encode(words.joined(separator: " ")))
        }
        if let suffix = quote.suffix.map(normalizedWords), !suffix.isEmpty {
            parts.append("-" + encode(suffix.prefix(contextWords).joined(separator: " ")))
        }
        return parts
    }

    /// A selection over several paragraphs, headings or list items. A browser looks for
    /// each of a fragment's terms within one block, so one running across two is never
    /// found: the start is taken from the first block and the end from the last. A
    /// heading of a word or two ("Features") is first found elsewhere (in the page's
    /// contents), so the start is the first block with more to it.
    private static func acrossBlocks(_ quote: TextQuote, blocks: [String]) -> [String] {
        let unspaced = isUnspaced(quote.exact)
        func substantial(_ block: String) -> Bool {
            unspaced ? block.count >= 6 : normalizedWords(block).count >= 3
        }
        var first = blocks.dropLast().firstIndex(where: substantial) ?? 0
        if first >= blocks.count - 1 { first = 0 }
        let last = blocks[blocks.count - 1]
        var parts: [String] = []
        if unspaced {
            // Widened to the punctuation around it, as a quote in one block is.
            let lead = first == 0 ? quote.prefix.map { before in String(before.reversed().prefix { !isClauseBreak($0) }.reversed()) } ?? "" : ""
            let tail = quote.suffix.map { after in String(after.prefix { !isClauseBreak($0) }) } ?? ""
            let opening = (lead + blocks[first]).drop(while: isClauseBreak)
            let closing = (last + tail).reversed().drop(while: isClauseBreak)
            let start = String(opening.prefix { !isClauseBreak($0) })
            let end = String(closing.prefix { !isClauseBreak($0) }.reversed())
            guard !start.isEmpty, !end.isEmpty else { return [encode(blocks[first])] }
            return [encode(start), encode(end)]
        }
        if first == 0, let prefix = quote.prefix.map(normalizedWords), !prefix.isEmpty {
            parts.append(encode(prefix.suffix(contextWords).joined(separator: " ")) + "-")
        }
        parts.append(encode(normalizedWords(blocks[first]).prefix(edgeWords).joined(separator: " ")))
        parts.append(encode(normalizedWords(last).suffix(edgeWords).joined(separator: " ")))
        if let suffix = quote.suffix.map(normalizedWords), !suffix.isEmpty {
            parts.append("-" + encode(suffix.prefix(contextWords).joined(separator: " ")))
        }
        return parts
    }

    /// Chinese and Japanese, written without spaces: a browser finds the text only where
    /// it starts and ends at a word, and a selection may start or end inside one. So the
    /// quote is widened to the punctuation around it (from the words before and after
    /// it on the page), where a word always ends; a long one is matched by its first and
    /// last clauses.
    private static func unspacedParts(_ quote: TextQuote) -> [String] {
        let exact = quote.exact.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.joined()
        let lead = quote.prefix.map { before in String(before.reversed().prefix { !isClauseBreak($0) }.reversed()) } ?? ""
        let tail = quote.suffix.map { after in String(after.prefix { !isClauseBreak($0) }) } ?? ""
        let whole = lead + exact + tail
        guard whole.count > maxUnspacedCharacters else { return [encode(whole)] }
        // Its first and last clauses: up to the first break, and from the last.
        guard let firstBreak = whole.firstIndex(where: isClauseBreak),
              let lastBreak = whole.lastIndex(where: isClauseBreak),
              whole.distance(from: whole.startIndex, to: firstBreak) <= maxClauseCharacters,
              whole.distance(from: lastBreak, to: whole.endIndex) <= maxClauseCharacters + 1,
              firstBreak < lastBreak
        else { return [encode(whole)] }
        let start = String(whole[..<firstBreak])
        let end = String(whole[whole.index(after: lastBreak)...])
        guard !start.isEmpty, !end.isEmpty else { return [encode(whole)] }
        return [encode(start), encode(end)]
    }

    /// Quotes in Chinese or Japanese longer than this are matched by their first and last clauses.
    static let maxUnspacedCharacters = 24
    /// A clause longer than this is no shorter way to the quote than the quote itself.
    static let maxClauseCharacters = 80

    /// Mostly Chinese or Japanese (or Korean without spaces): characters, not words.
    static func isUnspaced(_ text: String) -> Bool {
        let scalars = text.unicodeScalars.filter { !$0.properties.isWhitespace }
        let cjk = scalars.filter { (0x3040...0x30FF).contains($0.value) || (0x3400...0x9FFF).contains($0.value) }.count
        return cjk > 0 && cjk * 2 >= scalars.count
    }

    /// Where a clause ends: punctuation, Chinese and Japanese or Latin, or a space.
    static func isClauseBreak(_ character: Character) -> Bool {
        character.isWhitespace || "，。、；：！？,.;:!?（）()「」『』“”\"'《》【】…—".contains(character)
    }

    static func normalizedWords(_ text: String) -> [String] {
        text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /// Percent-encodes everything except unreserved ASCII, which also covers the
    /// characters that are syntax inside a text directive (`-`, `,`, `&`).
    static func encode(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: unreserved) ?? text
    }

    static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._~"
    )
}
