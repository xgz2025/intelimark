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

/// A highlight's words as they're shown. A highlight with a formula in it, saved before
/// formulas were read on one line, has the formula a symbol per line, as Safari copied it
/// ("bounded by\nΔ\n, we show that\nn\n=\nO\n(\nH\n2…"). Those symbols are put back on the
/// line around them ("bounded by Δ, we show that n=O(H2…"); other words are as saved.
public enum HighlightText {
    /// Lines this short are a formula's symbols.
    static let symbolLength = 3
    /// So many of them before the words are read as a formula's.
    static let symbolLines = 3

    public static func readable(_ quote: String) -> String {
        let lines = quote.components(separatedBy: .newlines)
        guard lines.count > symbolLines else { return quote }
        let pieces = lines.map { line in
            String(String.UnicodeScalarView(line.unicodeScalars.filter { !(0x2061...0x2064).contains($0.value) && $0.value != 0x200B }))
                .trimmingCharacters(in: .whitespaces)
        }.filter { !$0.isEmpty }
        let symbols = pieces.filter(isSymbol)
        // A list of short words ("Yes / No / Maybe", "苹果 / 香蕉 / 橘子") is left as it is:
        // only lines with a formula's marks in them are a formula's.
        guard symbols.count >= symbolLines, symbols.contains(where: isMath) else { return quote }
        var out = ""
        var previous: String?
        for piece in pieces {
            if let previous {
                switch (isSymbol(previous), isSymbol(piece)) {
                case (false, false): out += "\n"
                case (true, true): break
                case (false, true): out += " "
                case (true, false): if !(piece.first.map { ",.;:!?)]".contains($0) } ?? false) { out += " " }
                }
            }
            out += piece
            previous = piece
        }
        return out
    }

    /// A short line with no Chinese, Japanese or Korean in it: those are words, however short.
    static func isSymbol(_ piece: String) -> Bool {
        piece.unicodeScalars.count <= symbolLength && !piece.unicodeScalars.contains(where: isCJK)
    }

    /// An operator, bracket, Greek letter or math symbol: what a formula's lines have and a
    /// list's words don't.
    static func isMath(_ piece: String) -> Bool {
        piece.unicodeScalars.contains { scalar in
            "=+−-×÷/^_()[]{}<>|·′".unicodeScalars.contains(scalar)
                || (0x0370...0x03FF).contains(scalar.value) // Greek
                || (0x2070...0x209F).contains(scalar.value) // superscripts and subscripts
                || (0x2100...0x214F).contains(scalar.value) // letterlike (ℝ, ℋ)
                || (0x2190...0x22FF).contains(scalar.value) // arrows, operators (∑, ≤, ∈)
                || (0x27C0...0x2AFF).contains(scalar.value) // more operators
                || (0x1D400...0x1D7FF).contains(scalar.value) // math letters (𝑥)
        }
    }

    /// Whether the words hold a formula's own characters (Greek, operators such as ≤ or ∈,
    /// math letters like 𝑥, super- and subscripts, the invisible operators MathML adds), or
    /// are a formula as Safari once copied it, a symbol per line. A page shows those
    /// characters as MathML, which a browser's find-in-page doesn't match as written.
    /// Greek words (a page in Greek, "λόγος") are words, not a formula's letters.
    public static func hasFormula(_ text: String) -> Bool {
        let scalars = text.unicodeScalars
        let greek = scalars.filter(isGreek).count
        let greekIsWords = greek >= 2 && greek * 2 > scalars.filter(\.properties.isAlphabetic).count
        return scalars.contains { isFormulaScalar($0) && !(greekIsWords && isGreek($0)) } || readable(text) != text
    }

    /// A character found in formulas and rarely in running text: arrows, ™, ℃ and № are
    /// left out, as prose uses them and a page shows them as written.
    public static func isFormulaScalar(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x2103, 0x2109, 0x2116, 0x2122: false
        case 0x0370...0x03FF, // Greek
             0x2032...0x2034, // primes
             0x2061...0x2064, // invisible operators
             0x2070...0x209F, // superscripts and subscripts
             0x2100...0x214F, // letterlike (ℝ, ℋ)
             0x2200...0x22FF, // operators (∑, ≤, ∈)
             0x27C0...0x2AFF, // more operators
             0x1D400...0x1D7FF: // math letters (𝑥)
            true
        default: false
        }
    }

    static func isGreek(_ scalar: Unicode.Scalar) -> Bool {
        (0x0370...0x03FF).contains(scalar.value)
    }

    static func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xAC00...0xD7AF, 0xF900...0xFAFF, 0x20000...0x2FFFF: true
        default: false
        }
    }
}
