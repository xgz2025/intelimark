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

/// A page of a book, scanned to read or refer to later: titled by its book and page
/// ("Thinking, Fast and Slow · p. 42") and kept in the book's own group (📖).
public enum BookPage {
    /// What marks a book's group.
    public static let emoji = "📖"
    /// The book scanned last, offered first next time.
    public static let lastBookKey = "bookScan.lastBook"

    /// The page's number as printed in its first or last lines: a number alone ("42",
    /// "— 42 —", "第42页", "Page 42"), not a year or a figure in the text; or a front
    /// matter's roman numeral ("xii", "— iv —"; "XII" at the foot only, since at the head
    /// it's more often a chapter's number).
    public static func pageNumber(in lines: [String]) -> String? {
        let trimmed = lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !trimmed.isEmpty else { return nil }
        // The last lines first: most books print it at the foot.
        let foot = Array(trimmed.suffix(2).reversed())
        let edges = foot + Array(trimmed.prefix(2))
        let patterns: [Regex<(Substring, Substring)>] = [
            #/^[-–—·•\s]*(\d{1,4})[-–—·•\s]*$/#,
            #/^(?:p\.|page|pg\.?)\s*(\d{1,4})$/#.ignoresCase(),
            #/^第\s*(\d{1,4})\s*页$/#,
        ]
        for line in edges {
            for pattern in patterns {
                if let match = line.wholeMatch(of: pattern) {
                    let number = String(match.output.1)
                    // A year alone on a line ("2026") is a date, not a page.
                    if let value = Int(number), value >= 1900, value <= 2100 { continue }
                    return number
                }
            }
        }
        for (index, line) in edges.enumerated() {
            if let numeral = romanNumeral(in: line, upperCase: index < foot.count) { return numeral }
        }
        // A running head with its number at an edge ("42  THINKING, FAST AND SLOW", "依恋 第5章 193").
        for line in edges {
            if let match = line.firstMatch(of: #/^(\d{1,4})\s{2,}\S|\S\s{2,}(\d{1,4})$/#) {
                if let number = match.output.1 ?? match.output.2 { return String(number) }
            }
            if let match = line.wholeMatch(of: #/^.{0,24}(?:第\s*\d+\s*章|(?i:chapter|kapitel|chapitre|capítulo)\s*\d+)\s+(\d{1,4})$/#) {
                return String(match.output.1)
            }
            // A preface's head: "xii  PREFACE", "INTRODUCTION  xv".
            if let match = line.firstMatch(of: #/^([ivxlc]{1,7})\s{2,}\S|\S\s{2,}([ivxlc]{1,7})$/#),
               let numeral = match.output.1 ?? match.output.2, romanValue(String(numeral)) != nil {
                return String(numeral)
            }
        }
        return nil
    }

    /// A roman numeral alone on a line ("xii", "— iv —", "p. ix"), as printed; capitals
    /// only where `upperCase` allows them.
    static func romanNumeral(in line: String, upperCase: Bool) -> String? {
        let patterns: [Regex<(Substring, Substring)>] = [
            #/^[-–—·•\s]*([ivxlcIVXLC]{1,7})[-–—·•\s]*$/#,
            #/^(?:p\.|page|pg\.?)\s*([ivxlcIVXLC]{1,7})$/#.ignoresCase(),
        ]
        for pattern in patterns {
            guard let match = line.wholeMatch(of: pattern) else { continue }
            let numeral = String(match.output.1)
            let lower = numeral.lowercased()
            // All small or all capitals ("Xii" is a word read wrong), capitals at the foot.
            guard numeral == lower || (upperCase && numeral == numeral.uppercased()) else { return nil }
            return romanValue(lower) != nil ? numeral : nil
        }
        return nil
    }

    /// The value of a roman numeral in small letters, written as numerals are, up to a
    /// hundred (a front matter is never longer): nil for anything else ("mix", "vx").
    static func romanValue(_ numeral: String) -> Int? {
        guard !numeral.isEmpty, numeral.wholeMatch(of: #/c?(xc|xl|l?x{0,3})(ix|iv|v?i{0,3})/#) != nil else { return nil }
        let values: [Character: Int] = ["i": 1, "v": 5, "x": 10, "l": 50, "c": 100]
        var total = 0
        let digits = numeral.compactMap { values[$0] }
        for (index, value) in digits.enumerated() {
            total += index + 1 < digits.count && value < digits[index + 1] ? -value : value
        }
        return (1...100).contains(total) ? total : nil
    }
}
