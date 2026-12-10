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

/// What search finds an item by beyond its own text (Docs/release_1.1.0.md §4, B1 and B2),
/// kept in `search_terms` on this device only: derived, never synced, made again at will.
///
/// - **Facets:** a paper's authors, journal, DOI, publisher, abstract and keywords, and the
///   keywords understanding gave it, which the item's text may not hold.
/// - **Chinese and Japanese, in pairs:** the full-text index takes a run of Han or kana as
///   one word, so 依恋 isn't found in 成年人的依恋关系. Here each run is written as its
///   overlapping pairs (成年 年人 人的 的依 依恋 恋关 关系) and its last character, and a
///   query's runs are matched as the same pairs, side by side: found anywhere in a
///   sentence, whatever the words around it. Not by a word splitter, which splits by
///   context, so a word alone and the same word in a sentence may come out differently.
public enum SearchTerms {
    /// Raised when what's kept changes: every item's terms are then made again.
    public static let version = 1

    /// Characters of Chinese and Japanese kept for an item, about a long article's.
    public static let longestRun = 30_000

    // MARK: Making them

    /// The item's facets, as text the full-text index reads word by word.
    public static func facets(for item: ItemRecord) -> String {
        var parts: [String] = []
        if let article = item.typedFields?.article {
            parts += [article.author, article.venue, article.doi, article.publisher, article.abstract].compactMap { $0 }
            parts += article.keywords ?? []
        }
        parts += item.keywords
        return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    /// The item's Chinese and Japanese, in pairs: from everything search reads of it, its
    /// highlights and their notes included.
    public static func pairs(for item: ItemRecord, highlights: [HighlightRecord]) -> String {
        var sources: [String?] = [
            item.userTitle, item.aiTitle, item.sourceTitle, item.summary, item.note, item.siteName,
            item.imageDescription, item.text, item.ocrText, item.contentText, facets(for: item),
        ]
        sources += item.places.map(\.name)
        for highlight in highlights {
            sources.append(highlight.quote)
            sources.append(highlight.note)
        }
        return pairs(of: sources.compactMap { $0 }.joined(separator: "\n"))
    }

    /// Each run of Chinese or Japanese as its overlapping pairs and its last character; a
    /// run of one, that character. At most `longestRun` characters in all.
    public static func pairs(of text: String, limit: Int = longestRun) -> String {
        var tokens: [String] = []
        var used = 0
        for run in runs(in: text) {
            guard used < limit else { break }
            let characters = Array(run.prefix(limit - used))
            used += characters.count
            if characters.count == 1 {
                tokens.append(String(characters[0]))
                continue
            }
            for index in 0..<(characters.count - 1) {
                tokens.append(String(characters[index...index + 1]))
            }
            tokens.append(String(characters[characters.count - 1]))
        }
        return tokens.joined(separator: " ")
    }

    // MARK: Reading a query

    /// A query's part: a word of other scripts, or a run of Chinese or Japanese.
    public enum Term: Equatable, Sendable {
        case word(String)
        case run(String)
    }

    /// The query's words and runs, in order.
    public static func terms(in query: String) -> [Term] {
        var terms: [Term] = []
        var other = ""
        var run = ""
        func flushOther() {
            terms += other.split(whereSeparator: { $0.isWhitespace }).map { .word(String($0)) }
            other = ""
        }
        func flushRun() {
            if !run.isEmpty { terms.append(.run(run)) }
            run = ""
        }
        for character in query {
            if isChineseOrJapanese(character) {
                flushOther()
                run.append(character)
            } else {
                flushRun()
                other.append(character)
            }
        }
        flushOther()
        flushRun()
        return terms
    }

    /// The full-text pattern of a run, for the pairs column: its pairs side by side, or, for
    /// one character, any pair it starts (or the run it ends).
    public static func pairsPattern(for run: String) -> String? {
        let characters = Array(run).filter(isChineseOrJapanese)
        guard !characters.isEmpty else { return nil }
        if characters.count == 1 { return "pairs : \(characters[0])*" }
        let pairs = (0..<(characters.count - 1)).map { String(characters[$0...$0 + 1]) }
        return "pairs : \"\(pairs.joined(separator: " "))\""
    }

    // MARK: Scripts

    /// The runs of Chinese or Japanese in a text.
    static func runs(in text: String) -> [String] {
        var runs: [String] = []
        var current = ""
        for character in text {
            if isChineseOrJapanese(character) {
                current.append(character)
            } else if !current.isEmpty {
                runs.append(current)
                current = ""
            }
        }
        if !current.isEmpty { runs.append(current) }
        return runs
    }

    /// Han (with its iteration mark), hiragana or katakana: the scripts written without
    /// spaces between words. Not Hangul, which has them.
    static func isChineseOrJapanese(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        switch scalar.value {
        case 0x3005, 0x3007,           // 々 〇
             0x3040...0x309F,          // Hiragana
             0x30A0...0x30FF,          // Katakana (with ー)
             0x31F0...0x31FF,          // Katakana phonetic extensions
             0x3400...0x4DBF,          // CJK Extension A
             0x4E00...0x9FFF,          // CJK Unified Ideographs
             0xF900...0xFAFF,          // CJK Compatibility Ideographs
             0xFF66...0xFF9D,          // Halfwidth katakana
             0x20000...0x323AF:        // CJK Extensions B–H
            return true
        default:
            return false
        }
    }
}
