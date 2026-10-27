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

        let parts = isUnspaced(quote.exact) ? unspacedParts(quote) : spacedParts(quote, words: words)

        var base = pageURL.absoluteString
        if let range = base.range(of: ":~:") {
            base = String(base[..<range.lowerBound])          // replace an existing directive
        }
        let separator = base.contains("#") ? ":~:text=" : "#:~:text="
        return URL(string: base + separator + parts.joined(separator: ","))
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
