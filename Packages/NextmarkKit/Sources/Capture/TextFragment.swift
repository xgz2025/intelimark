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

    public static func url(for pageURL: URL, quote: TextQuote) -> URL? {
        let words = normalizedWords(quote.exact)
        guard !words.isEmpty else { return nil }

        let blocks = quote.exact.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let parts = blocks.count > 1 ? acrossBlocks(quote, blocks: blocks)
            : isUnspaced(quote.exact) ? unspacedParts(quote) : spacedParts(quote, words: words)

        var base = pageURL.absoluteString
        if let range = base.range(of: ":~:") {
            base = String(base[..<range.lowerBound])          // replace an existing directive
        }
        let separator = base.contains("#") ? ":~:text=" : "#:~:text="
        return URL(string: base + separator + parts.joined(separator: ","))
    }

    /// One link to several quotes on a page: Safari scrolls to the first and marks every
    /// one. It's kept under `limit` characters, the last quotes left out first.
    public static func url(for pageURL: URL, quotes: [TextQuote], limit: Int = 8_000) -> URL? {
        var link: String?
        for quote in quotes {
            guard let single = url(for: pageURL, quote: quote)?.absoluteString, let directive = single.range(of: ":~:text=") else {
                continue
            }
            guard let current = link else {
                link = single
                continue
            }
            let longer = current + "&text=" + single[directive.upperBound...]
            if longer.count > limit { break }
            link = longer
        }
        return link.flatMap { URL(string: $0) }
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
