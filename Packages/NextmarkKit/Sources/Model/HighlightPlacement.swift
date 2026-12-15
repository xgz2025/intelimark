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

/// Where a highlight is in an article's updated copy (Docs/release_1.1.0.md §5.13, O6):
/// found as it was (not recorded), moved (its words found close by, or changed a little),
/// or no longer on the page. Highlights are never deleted for it.
public struct HighlightPlacement: Codable, Sendable, Equatable {
    public enum State: String, Codable, Sendable {
        case moved, missing
    }

    public var state: State
    /// Where it moved: the words found, with the words around them, to draw them.
    public var quote: TextQuote?

    public init(state: State, quote: TextQuote? = nil) {
        self.state = state
        self.quote = quote
    }

    public static let missing = HighlightPlacement(state: .missing)
}

/// Finds a highlight's words again in an article's text, in this order (§5.13):
/// 1. its exact words with the same words around them;
/// 2. its exact words alone, where they appear once;
/// 3. close words (90% alike), marked as moved.
/// Like the page script (`findHighlight`), it compares letters, not spaces or line breaks.
public enum HighlightRefinder {
    public enum Result: Equatable, Sendable {
        case found
        case moved(TextQuote)
        case missing
    }

    /// How alike changed words must be to be the highlight, moved.
    public static let closeness = 0.9
    /// Letters of the words around compared in step 1, nearest first.
    static let contextLetters = 24
    /// Context kept around words found moved, as a highlight saved in Safari keeps.
    static let contextLength = 48
    /// Words too short to tell from others like them when changed, or too long to compare.
    static let fuzzyLetters = 8...1_500
    /// Letters at either end a highlight may have that the copy hasn't, and the fewest left.
    static let maxTrim = 3
    static let trimmedLetters = 16

    /// The placements of highlights (by ID) that aren't where they were.
    public static func placements(of quotes: [String: TextQuote], in text: String) -> [String: HighlightPlacement] {
        guard !quotes.isEmpty else { return [:] }
        let letters = Letters(text)
        var placements: [String: HighlightPlacement] = [:]
        for (id, quote) in quotes {
            switch place(quote, in: letters) {
            case .found: continue
            case .moved(let moved): placements[id] = HighlightPlacement(state: .moved, quote: moved)
            case .missing: placements[id] = .missing
            }
        }
        return placements
    }

    public static func place(_ quote: TextQuote, in text: String) -> Result {
        place(quote, in: Letters(text))
    }

    static func place(_ quote: TextQuote, in text: Letters) -> Result {
        let exact = Letters.letters(of: quote.exact)
        guard !exact.isEmpty else { return .missing }
        let prefix = Array(Letters.letters(of: quote.prefix ?? "").suffix(contextLetters))
        let suffix = Array(Letters.letters(of: quote.suffix ?? "").prefix(contextLetters))
        let starts = text.occurrences(of: exact, limit: 50)
        // 1. With the same words around.
        if starts.contains(where: { text.has(prefix, endingAt: $0) && text.has(suffix, startingAt: $0 + exact.count) }) {
            return .found
        }
        // 2. Alone, once.
        if starts.count == 1 { return .found }
        // The same words more than once, none with its words around: the likeliest place.
        if let best = starts.max(by: { text.contextScore(prefix, suffix, at: $0, length: exact.count) < text.contextScore(prefix, suffix, at: $1, length: exact.count) }) {
            return .moved(text.quote(from: best, to: best + exact.count))
        }
        // Its words saved before formulas were read on one line, a symbol at a time
        // ("H 2 ϵ 2"), where the copy now has "H²/ϵ²": compared without brackets and scripts.
        if starts.isEmpty, case let folded = Letters.folded(exact), !folded.isEmpty,
           !Letters(scalars: Letters.folded(text.letters)).occurrences(of: folded, limit: 1).isEmpty {
            return .found
        }
        // A few letters at either end the copy hasn't, as the page script allows
        // (`findHighlight`): a hidden spacing letter saved with it (arXiv's), now left out.
        if starts.isEmpty, exact.count > trimmedLetters {
            for cut in 1...(2 * maxTrim) {
                for start in stride(from: min(cut, maxTrim), through: max(0, cut - maxTrim), by: -1) {
                    let part = Array(exact[start..<(exact.count - (cut - start))])
                    if part.count >= trimmedLetters, !text.occurrences(of: part, limit: 1).isEmpty { return .found }
                }
            }
        }
        // 3. Close words.
        guard fuzzyLetters.contains(exact.count), let match = closest(exact, in: text) else { return .missing }
        return .moved(text.quote(from: match.lowerBound, to: match.upperBound))
    }

    /// The letters most like `pattern`, at least `closeness` alike: found around where a
    /// piece of it (its start, middle or end) still is.
    static func closest(_ pattern: [Unicode.Scalar], in text: Letters) -> Range<Int>? {
        let count = pattern.count
        let seed = min(8, max(3, count / 3))
        let seedOffsets = Set([0, count / 2 - seed / 2, count - seed])
        let slack = max(4, count / 10 + 2)
        let allowed = Int((Double(count) * (1 - closeness)).rounded(.down))
        var best: (distance: Int, range: Range<Int>)?
        var tried = Set<Int>()
        for offset in seedOffsets.sorted() {
            let piece = Array(pattern[offset..<(offset + seed)])
            for at in text.occurrences(of: piece, limit: 6) {
                let start = at - offset
                let from = max(0, start - slack)
                let to = min(text.letters.count, start + count + slack)
                guard from < to, tried.insert(from).inserted else { continue }
                guard let match = align(pattern, in: text.letters, from: from, to: to), match.distance <= allowed else { continue }
                if match.distance < (best?.distance ?? .max) { best = match }
                if match.distance == 0 { return match.range }
            }
        }
        return best?.range
    }

    /// The fewest edits that turn `pattern` into some run of `text[from..<to]`, and that run
    /// (a semi-global alignment: the run may start and end anywhere in the window).
    static func align(_ pattern: [Unicode.Scalar], in text: [Unicode.Scalar], from: Int, to: Int) -> (distance: Int, range: Range<Int>)? {
        let width = to - from
        guard width > 0, !pattern.isEmpty else { return nil }
        var previous = [Int](repeating: 0, count: width + 1)
        var previousStart = Array(0...width)
        var current = [Int](repeating: 0, count: width + 1)
        var currentStart = [Int](repeating: 0, count: width + 1)
        for i in 1...pattern.count {
            current[0] = i
            currentStart[0] = 0
            let letter = pattern[i - 1]
            for j in 1...width {
                var cost = previous[j - 1] + (letter == text[from + j - 1] ? 0 : 1)
                var start = previousStart[j - 1]
                if previous[j] + 1 < cost {
                    cost = previous[j] + 1
                    start = previousStart[j]
                }
                if current[j - 1] + 1 < cost {
                    cost = current[j - 1] + 1
                    start = currentStart[j - 1]
                }
                current[j] = cost
                currentStart[j] = start
            }
            swap(&previous, &current)
            swap(&previousStart, &currentStart)
        }
        var end = 1
        for j in 1...width where previous[j] < previous[end] { end = j }
        let start = previousStart[end]
        guard start < end else { return nil }
        return (previous[end], (from + start)..<(from + end))
    }

    /// A text's letters (no spaces or line breaks), each with where it is in the text.
    struct Letters {
        let scalars: [Unicode.Scalar]
        let letters: [Unicode.Scalar]
        /// For each letter, its index in `scalars`.
        let positions: [Int]

        init(_ text: String) {
            scalars = Array(text.unicodeScalars)
            var letters: [Unicode.Scalar] = []
            var positions: [Int] = []
            letters.reserveCapacity(scalars.count)
            positions.reserveCapacity(scalars.count)
            for (index, scalar) in scalars.enumerated() where !scalar.properties.isWhitespace {
                letters.append(scalar)
                positions.append(index)
            }
            self.letters = letters
            self.positions = positions
        }

        static func letters(of text: String) -> [Unicode.Scalar] {
            text.unicodeScalars.filter { !$0.properties.isWhitespace }
        }

        /// Letters alone, to search in.
        init(scalars letters: [Unicode.Scalar]) {
            scalars = letters
            self.letters = letters
            positions = Array(letters.indices)
        }

        /// Letters without a formula's brackets, slashes, roots, accents and invisible
        /// operators, raised and lowered characters as the plain ones: as the page script
        /// compares them (`folded` in Extensions/Shared/Highlights.js).
        static func folded(_ letters: [Unicode.Scalar]) -> [Unicode.Scalar] {
            letters.compactMap { letter in
                if foldedAway.contains(letter) || (0x0300...0x036F).contains(letter.value) || (0x20D0...0x20FF).contains(letter.value)
                    || (0x2061...0x2064).contains(letter.value) || letter.value == 0x200B {
                    return nil
                }
                return unscripted[letter] ?? letter
            }
        }

        static let foldedAway = Set("()[]{}/^_√ˆ˜¯‾˙¨".unicodeScalars)
        static let unscripted: [Unicode.Scalar: Unicode.Scalar] = {
            var table: [Unicode.Scalar: Unicode.Scalar] = [:]
            for scripts in [MathText.superscripts, MathText.subscripts] {
                for (plain, raised) in scripts {
                    guard let key = raised.unicodeScalars.first, var value = plain.unicodeScalars.first else { continue }
                    if value == "-" { value = "−" }
                    if table[key] == nil || value == "−" { table[key] = value }
                }
            }
            return table
        }()

        /// Where `pattern` starts in the letters, at most `limit` places.
        func occurrences(of pattern: [Unicode.Scalar], limit: Int) -> [Int] {
            guard let first = pattern.first, pattern.count <= letters.count else { return [] }
            var found: [Int] = []
            var index = 0
            let last = letters.count - pattern.count
            while index <= last, found.count < limit {
                if letters[index] == first, letters[index..<(index + pattern.count)].elementsEqual(pattern) {
                    found.append(index)
                }
                index += 1
            }
            return found
        }

        func has(_ prefix: [Unicode.Scalar], endingAt end: Int) -> Bool {
            prefix.isEmpty || (end >= prefix.count && letters[(end - prefix.count)..<end].elementsEqual(prefix))
        }

        func has(_ suffix: [Unicode.Scalar], startingAt start: Int) -> Bool {
            suffix.isEmpty || (start + suffix.count <= letters.count && letters[start..<(start + suffix.count)].elementsEqual(suffix))
        }

        /// How many letters around match, nearest first.
        func contextScore(_ prefix: [Unicode.Scalar], _ suffix: [Unicode.Scalar], at start: Int, length: Int) -> Int {
            var score = 0
            while score < prefix.count, start - 1 - score >= 0, letters[start - 1 - score] == prefix[prefix.count - 1 - score] {
                score += 1
            }
            var same = 0
            let end = start + length
            while same < suffix.count, end + same < letters.count, letters[end + same] == suffix[same] {
                same += 1
            }
            return score + same
        }

        /// The text of letters `from..<to`, as written, with the words around it.
        func quote(from: Int, to: Int) -> TextQuote {
            let start = positions[from]
            let end = positions[to - 1] + 1
            let exact = Self.string(scalars[start..<end])
            let before = max(0, start - HighlightRefinder.contextLength)
            var prefix = Self.string(scalars[before..<start])
            // Whole words only, as a text fragment matches them.
            if before > 0, !scalars[before - 1].properties.isWhitespace, let space = prefix.firstIndex(where: \.isWhitespace) {
                prefix = String(prefix[space...])
            }
            let after = min(scalars.count, end + HighlightRefinder.contextLength)
            var suffix = Self.string(scalars[end..<after])
            if after < scalars.count, !scalars[after].properties.isWhitespace, let space = suffix.lastIndex(where: \.isWhitespace) {
                suffix = String(suffix[..<space])
            }
            let trimmedPrefix = prefix.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedSuffix = suffix.trimmingCharacters(in: .whitespacesAndNewlines)
            return TextQuote(
                exact: exact, prefix: trimmedPrefix.isEmpty ? nil : trimmedPrefix, suffix: trimmedSuffix.isEmpty ? nil : trimmedSuffix
            )
        }

        static func string(_ scalars: ArraySlice<Unicode.Scalar>) -> String {
            var view = String.UnicodeScalarView()
            view.append(contentsOf: scalars)
            return String(view)
        }
    }
}
