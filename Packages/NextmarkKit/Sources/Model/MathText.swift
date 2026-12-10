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

/// A paper's title or abstract with its math as it reads on the page: arXiv and others
/// keep it as TeX ("$\mathcal{O}(n^2)$ attention with $\alpha$-entmax"), which their
/// pages draw and a plain line of text can't. Here it's written in Unicode's symbols
/// ("𝒪(n²) attention with α-entmax"): Greek letters, operators, ℝ and 𝒪, superscripts
/// and subscripts, fractions as a/b.
public enum MathText {
    public static func unicode(_ text: String) -> String {
        guard text.contains("$") || text.contains("\\") else { return text }
        let chars = Array(text)
        var out = ""
        var i = 0
        while i < chars.count {
            let c = chars[i]
            // $$…$$, \[…\], \(…\): math, always. $…$: math when it reads as TeX, not "$5 to $10".
            if c == "$", i + 1 < chars.count, chars[i + 1] == "$", let end = find(["$", "$"], in: chars, from: i + 2) {
                out += render(chars[(i + 2)..<end])
                i = end + 2
            } else if c == "\\", i + 1 < chars.count, let close = closing[chars[i + 1]], let end = find(["\\", close], in: chars, from: i + 2) {
                out += render(chars[(i + 2)..<end])
                i = end + 2
            } else if c == "\\", i + 1 < chars.count, "$%&#_{}".contains(chars[i + 1]) {
                out.append(chars[i + 1])
                i += 2
            } else if c == "$", let end = find(["$"], in: chars, from: i + 1), looksLikeMath(chars[(i + 1)..<end]) {
                out += render(chars[(i + 1)..<end])
                i = end + 1
            } else {
                out.append(c)
                i += 1
            }
        }
        return out
    }

    private static let closing: [Character: Character] = ["(": ")", "[": "]"]

    private static func find(_ needle: [Character], in chars: [Character], from start: Int) -> Int? {
        guard start <= chars.count - needle.count else { return nil }
        for index in start...(chars.count - needle.count) where Array(chars[index..<(index + needle.count)]) == needle {
            // An escaped dollar isn't the end.
            if needle == ["$"], index > 0, chars[index - 1] == "\\" { continue }
            return index
        }
        return nil
    }

    /// TeX, not prices: no space just inside it, and a command, a script or a brace in
    /// it, or a short formula of letters with no spaces ("$n$", "$O(n)$", "$k=2$").
    static func looksLikeMath(_ content: ArraySlice<Character>) -> Bool {
        guard let first = content.first, let last = content.last, !first.isWhitespace, !last.isWhitespace else { return false }
        if content.contains(where: { "\\^_{}".contains($0) }) { return true }
        return content.count <= 12 && !first.isNumber && content.contains(where: \.isLetter)
            && content.allSatisfy { $0.isLetter || $0.isNumber || "()[]+-=*/,.|<>".contains($0) }
    }

    static func render(_ content: ArraySlice<Character>) -> String {
        var reader = Reader(chars: Array(content))
        let text = reader.render(until: nil)
        return text.replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private struct Reader {
        let chars: [Character]
        var i = 0

        mutating func render(until end: Character?) -> String {
            var out = ""
            while i < chars.count {
                let c = chars[i]
                i += 1
                if let end, c == end { return out }
                switch c {
                case "\\": out += command()
                case "{": out += render(until: "}")
                case "^", "_": out += MathText.script(argument(), up: c == "^")
                case "~": out += " "
                case "'": out += "′"
                case "-": out += "−"
                default: out.append(c)
                }
            }
            return out
        }

        /// The next group, command or character.
        mutating func argument() -> String {
            while i < chars.count, chars[i].isWhitespace { i += 1 }
            guard i < chars.count else { return "" }
            let c = chars[i]
            i += 1
            switch c {
            case "{": return render(until: "}")
            case "\\": return command()
            default: return String(c)
            }
        }

        mutating func command() -> String {
            guard i < chars.count else { return "" }
            guard chars[i].isLetter else {
                let c = chars[i]
                i += 1
                switch c {
                case ",", ";", ":", " ": return " "
                case "!": return ""
                case "|": return "‖"
                default: return String(c)
                }
            }
            var name = ""
            while i < chars.count, chars[i].isLetter {
                name.append(chars[i])
                i += 1
            }
            switch name {
            case "mathbb", "mathbbm", "bb": return argument().map { MathText.doubleStruck[$0] ?? String($0) }.joined()
            case "mathcal", "mathscr", "cal": return argument().map { MathText.scriptLetters[$0] ?? String($0) }.joined()
            case "mathrm", "mathbf", "mathit", "mathsf", "mathtt", "mathfrak", "text", "textrm", "textbf", "textit", "texttt",
                 "textsf", "emph", "boldsymbol", "bm", "operatorname", "mbox", "hbox":
                return argument()
            case "frac", "dfrac", "tfrac", "cfrac":
                let (top, bottom) = (argument(), argument())
                return MathText.grouped(top) + "/" + MathText.grouped(bottom)
            case "sqrt":
                if i < chars.count, chars[i] == "[" {
                    while i < chars.count, chars[i] != "]" { i += 1 }
                    i += 1
                }
                return "√" + MathText.grouped(argument())
            case "hat", "widehat": return MathText.accented(argument(), "\u{0302}")
            case "bar", "overline": return MathText.accented(argument(), "\u{0304}")
            case "tilde", "widetilde": return MathText.accented(argument(), "\u{0303}")
            case "vec": return MathText.accented(argument(), "\u{20D7}")
            case "dot": return MathText.accented(argument(), "\u{0307}")
            case "ddot": return MathText.accented(argument(), "\u{0308}")
            case "left", "right", "bigl", "bigr", "Bigl", "Bigr", "biggl", "biggr", "big", "Big", "bigg", "Bigg":
                // An invisible delimiter, "\left.", is nothing.
                if i < chars.count, chars[i] == "." { i += 1 }
                return ""
            case "displaystyle", "textstyle", "scriptstyle", "limits", "nolimits", "mathstrut":
                return ""
            case "quad", "qquad": return " "
            default:
                if let symbol = MathText.symbols[name] { return symbol }
                return name
            }
        }
    }

    static func grouped(_ text: String) -> String {
        text.count > 1 && text.contains(where: { " +−-·×/=".contains($0) }) ? "(" + text + ")" : text
    }

    static func accented(_ text: String, _ mark: Character) -> String {
        text.count == 1 ? text + String(mark) : text
    }

    /// Raised or lowered where Unicode has every character of it, else "^(…)" or "_(…)".
    static func script(_ text: String, up: Bool) -> String {
        let table = up ? superscripts : subscripts
        let mapped = text.compactMap { table[$0] }
        if !text.isEmpty, mapped.count == text.count { return String(mapped) }
        if up, text == "′" || text == "′′" { return text }
        let mark = up ? "^" : "_"
        return text.count == 1 ? mark + text : mark + "(" + text + ")"
    }

    public static let superscripts: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        "+": "⁺", "−": "⁻", "-": "⁻", "=": "⁼", "(": "⁽", ")": "⁾", "*": "*", "∗": "*", "′": "′", "⊤": "ᵀ",
        "a": "ᵃ", "b": "ᵇ", "c": "ᶜ", "d": "ᵈ", "e": "ᵉ", "f": "ᶠ", "g": "ᵍ", "h": "ʰ", "i": "ⁱ", "j": "ʲ", "k": "ᵏ",
        "l": "ˡ", "m": "ᵐ", "n": "ⁿ", "o": "ᵒ", "p": "ᵖ", "r": "ʳ", "s": "ˢ", "t": "ᵗ", "u": "ᵘ", "v": "ᵛ", "w": "ʷ",
        "x": "ˣ", "y": "ʸ", "z": "ᶻ", "A": "ᴬ", "B": "ᴮ", "D": "ᴰ", "E": "ᴱ", "G": "ᴳ", "H": "ᴴ", "I": "ᴵ", "J": "ᴶ",
        "K": "ᴷ", "L": "ᴸ", "M": "ᴹ", "N": "ᴺ", "O": "ᴼ", "P": "ᴾ", "R": "ᴿ", "T": "ᵀ", "U": "ᵁ", "V": "ⱽ", "W": "ᵂ",
    ]

    public static let subscripts: [Character: Character] = [
        "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉",
        "+": "₊", "−": "₋", "-": "₋", "=": "₌", "(": "₍", ")": "₎",
        "a": "ₐ", "e": "ₑ", "h": "ₕ", "i": "ᵢ", "j": "ⱼ", "k": "ₖ", "l": "ₗ", "m": "ₘ", "n": "ₙ", "o": "ₒ", "p": "ₚ",
        "r": "ᵣ", "s": "ₛ", "t": "ₜ", "u": "ᵤ", "v": "ᵥ", "x": "ₓ",
    ]

    static let doubleStruck: [Character: String] = {
        var table: [Character: String] = ["C": "ℂ", "H": "ℍ", "N": "ℕ", "P": "ℙ", "Q": "ℚ", "R": "ℝ", "Z": "ℤ", "1": "𝟙"]
        for (offset, letter) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated() where table[letter] == nil {
            table[letter] = UnicodeScalar(0x1D538 + offset).map { String(Character($0)) }
        }
        return table
    }()

    static let scriptLetters: [Character: String] = {
        var table: [Character: String] = [
            "B": "ℬ", "E": "ℰ", "F": "ℱ", "H": "ℋ", "I": "ℐ", "L": "ℒ", "M": "ℳ", "R": "ℛ",
        ]
        for (offset, letter) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated() where table[letter] == nil {
            table[letter] = UnicodeScalar(0x1D49C + offset).map { String(Character($0)) }
        }
        return table
    }()

    static let symbols: [String: String] = [
        // Greek
        "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "epsilon": "ϵ", "varepsilon": "ε", "zeta": "ζ", "eta": "η",
        "theta": "θ", "vartheta": "ϑ", "iota": "ι", "kappa": "κ", "lambda": "λ", "mu": "μ", "nu": "ν", "xi": "ξ",
        "pi": "π", "varpi": "ϖ", "rho": "ρ", "varrho": "ϱ", "sigma": "σ", "varsigma": "ς", "tau": "τ", "upsilon": "υ",
        "phi": "ϕ", "varphi": "φ", "chi": "χ", "psi": "ψ", "omega": "ω",
        "Gamma": "Γ", "Delta": "Δ", "Theta": "Θ", "Lambda": "Λ", "Xi": "Ξ", "Pi": "Π", "Sigma": "Σ", "Upsilon": "Υ",
        "Phi": "Φ", "Psi": "Ψ", "Omega": "Ω",
        // Operators and relations
        "times": "×", "cdot": "·", "pm": "±", "mp": "∓", "div": "÷", "ast": "∗", "star": "⋆", "circ": "∘", "bullet": "•",
        "leq": "≤", "le": "≤", "geq": "≥", "ge": "≥", "neq": "≠", "ne": "≠", "approx": "≈", "sim": "∼", "simeq": "≃",
        "cong": "≅", "equiv": "≡", "propto": "∝", "ll": "≪", "gg": "≫", "prec": "≺", "succ": "≻", "preceq": "⪯", "succeq": "⪰",
        "in": "∈", "notin": "∉", "ni": "∋", "subset": "⊂", "subseteq": "⊆", "supset": "⊃", "supseteq": "⊇",
        "cup": "∪", "cap": "∩", "setminus": "∖", "emptyset": "∅", "varnothing": "∅", "forall": "∀", "exists": "∃",
        "neg": "¬", "lnot": "¬", "land": "∧", "wedge": "∧", "lor": "∨", "vee": "∨", "oplus": "⊕", "otimes": "⊗", "odot": "⊙",
        "top": "⊤", "bot": "⊥", "perp": "⊥", "mid": "|", "parallel": "∥", "Vert": "‖", "vert": "|",
        "to": "→", "rightarrow": "→", "leftarrow": "←", "gets": "←", "Rightarrow": "⇒", "Leftarrow": "⇐", "implies": "⇒",
        "leftrightarrow": "↔", "Leftrightarrow": "⇔", "iff": "⇔", "mapsto": "↦", "uparrow": "↑", "downarrow": "↓",
        "longrightarrow": "⟶", "hookrightarrow": "↪",
        "sum": "∑", "prod": "∏", "coprod": "∐", "int": "∫", "iint": "∬", "oint": "∮", "partial": "∂", "nabla": "∇",
        "infty": "∞", "ell": "ℓ", "hbar": "ℏ", "Re": "ℜ", "Im": "ℑ", "aleph": "ℵ", "wp": "℘", "dagger": "†", "prime": "′",
        "langle": "⟨", "rangle": "⟩", "lfloor": "⌊", "rfloor": "⌋", "lceil": "⌈", "rceil": "⌉", "lbrace": "{", "rbrace": "}",
        "ldots": "…", "cdots": "⋯", "dots": "…", "vdots": "⋮", "ddots": "⋱", "angle": "∠", "triangle": "△", "square": "□",
        "checkmark": "✓", "degree": "°", "S": "§", "P": "¶",
        // Named functions, upright
        "log": "log", "ln": "ln", "exp": "exp", "sin": "sin", "cos": "cos", "tan": "tan", "max": "max", "min": "min",
        "argmax": "argmax", "argmin": "argmin", "lim": "lim", "sup": "sup", "inf": "inf", "det": "det", "dim": "dim",
        "Pr": "Pr", "deg": "deg", "gcd": "gcd", "bmod": "mod", "pmod": "mod", "mod": "mod",
    ]
}
