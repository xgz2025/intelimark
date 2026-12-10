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
        guard symbols.count >= symbolLines else { return quote }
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

    static func isSymbol(_ piece: String) -> Bool {
        piece.unicodeScalars.count <= symbolLength
    }
}
