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

/// A formula (MathML) written on one line, as it reads: "n = O(H²/ϵ² (Δ + log 1/δ))". The
/// Reader's copy keeps its text this way, as the page script (`laterwiseMathLine` in
/// Extensions/Shared/Highlights.js) saves a highlight's words, so that a highlight with a
/// formula in it is found again in the copy. Keep the two alike: a test runs both.
enum MathLine {
    static func line(of node: ReaderHTML.Node) -> String {
        var text = collapsed(part(node).text)
        for (pattern, template) in tidying {
            text = text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        return trimmed(text)
    }

    private static let tidying = [(#"([(\[{⟨⌊⌈]) "#, "$1"), (#" ([)\]}⟩⌋⌉,;])"#, "$1")]

    enum Kind {
        case none, function, relation, binary, open, close, separator, spaced
    }

    struct Part {
        var text: String
        var kind: Kind = .none
        static let none = Part(text: "")
    }

    static let relations = Set("=≠<>≤≥≈∼≃≅≡∝≪≫∈∉∋⊂⊆⊃⊇→←⇒⇐⇔↔↦⟶≺≻⪯⪰∣".unicodeScalars)
    static let binaries = Set("+−-±∓×·÷∗⋆∘⊕⊗⊙∪∩∧∨∖".unicodeScalars)
    static let opens = Set("([{⟨⌊⌈".unicodeScalars)
    static let closes = Set(")]}⟩⌋⌉".unicodeScalars)
    static let limits = Set("∑∏∐∫∬∭∮⋃⋂⨁⨂⋁⋀".unicodeScalars)
    static let accentMarks: [Unicode.Scalar: String] = [
        "^": "\u{0302}", "ˆ": "\u{0302}", "~": "\u{0303}", "˜": "\u{0303}", "¯": "\u{0304}", "‾": "\u{0304}",
        "˙": "\u{0307}", "¨": "\u{0308}", "→": "\u{20D7}", "\u{20D7}": "\u{20D7}",
    ]
    static let accentTokens = Set("ˆ˜¯‾˙¨^~".unicodeScalars)

    static func part(_ node: ReaderHTML.Node) -> Part {
        guard node.name != "#text" else { return .none }
        let kids = node.children.filter { $0.name != "#text" }
        func child(_ index: Int) -> Part { index < kids.count ? part(kids[index]) : .none }
        switch node.name {
        case "annotation", "annotation-xml", "mphantom", "mprescripts", "none":
            return .none
        case "semantics":
            return child(0)
        case "mi":
            let token = trimmed(self.token(node))
            let isName = token.unicodeScalars.count >= 2 && token.unicodeScalars.allSatisfy { ("A"..."Z").contains($0) || ("a"..."z").contains($0) }
            return Part(text: token, kind: isName ? .function : .none)
        case "mn", "ms":
            return Part(text: trimmed(token(node)))
        case "mtext":
            return Part(text: token(node))
        case "mspace":
            return Part(text: " ")
        case "mo":
            let token = trimmed(self.token(node))
            guard let scalar = token.unicodeScalars.first else { return .none }
            let single = token.unicodeScalars.count == 1
            if single, relations.contains(scalar) { return Part(text: token, kind: .relation) }
            if single, binaries.contains(scalar) { return Part(text: token, kind: .binary) }
            if single, opens.contains(scalar) { return Part(text: token, kind: .open) }
            if single, closes.contains(scalar) { return Part(text: token, kind: .close) }
            if token == "," || token == ";" { return Part(text: token, kind: .separator) }
            return Part(text: token)
        case "msup":
            let base = child(0)
            return Part(text: base.text + script(child(1).text, up: true), kind: base.kind == .function ? .function : .none)
        case "msub":
            let base = child(0)
            return Part(text: base.text + script(child(1).text, up: false), kind: base.kind == .function ? .function : .none)
        case "msubsup", "munderover":
            let base = child(0)
            return Part(text: base.text + script(child(1).text, up: false) + script(child(2).text, up: true), kind: limitsKind(base))
        case "munder":
            let base = child(0)
            if attribute(node, "accentunder") == "true" { return Part(text: base.text) }
            return Part(text: base.text + script(child(1).text, up: false), kind: limitsKind(base))
        case "mover":
            let base = child(0)
            let token = kids.count > 1 ? trimmed(self.token(kids[1])) : ""
            let single = token.unicodeScalars.count == 1
            if attribute(node, "accent") == "true" || (kids.count > 1 && attribute(kids[1], "accent") == "true")
                || (single && token.unicodeScalars.first.map(accentTokens.contains) == true) {
                let mark = token.unicodeScalars.first.flatMap { single ? accentMarks[$0] : nil } ?? ""
                return Part(text: !mark.isEmpty && base.text.unicodeScalars.count == 1 ? base.text + mark : base.text)
            }
            return Part(text: base.text + script(child(1).text, up: true), kind: limitsKind(base))
        case "mfrac":
            return Part(text: grouped(trimmed(child(0).text)) + "/" + grouped(trimmed(child(1).text)), kind: .spaced)
        case "msqrt":
            return Part(text: "√" + grouped(trimmed(row(kids).text)))
        case "mroot":
            return Part(text: "√" + grouped(trimmed(child(0).text)))
        case "mfenced":
            let open = node.attributes["open"] ?? "("
            let close = node.attributes["close"] ?? ")"
            return Part(text: open + kids.map { trimmed(part($0).text) }.joined(separator: ", ") + close)
        case "mtable", "mtr", "mlabeledtr":
            let cells = (node.name == "mlabeledtr" ? Array(kids.dropFirst()) : kids).map { trimmed(part($0).text) }.filter { !$0.isEmpty }
            return Part(text: cells.joined(separator: node.name == "mtable" ? "; " : " "))
        default:
            return row(kids)
        }
    }

    /// Parts side by side, spaced as a formula is read: "a + b", "−b", "log n", "f(x)".
    static func row(_ kids: [ReaderHTML.Node]) -> Part {
        var out = ""
        var previous: Kind?
        var shown = 0
        var only = Kind.none
        for kid in kids {
            let part = part(kid)
            var text = part.text
            if trimmed(text).isEmpty {
                if !text.isEmpty { out += " " }
                continue
            }
            switch part.kind {
            case .relation:
                text = " " + text + " "
            case .binary:
                if let previous, ![.relation, .binary, .open, .separator].contains(previous) { text = " " + text + " " }
            case .separator:
                text += " "
            default:
                break
            }
            if let previous, previous == .function || previous == .spaced,
               ![.relation, .binary, .separator, .close].contains(part.kind),
               !(previous == .function && text.unicodeScalars.first.map { "([{⟨".unicodeScalars.contains($0) } == true) {
                out += " "
            }
            out += text
            previous = part.kind
            shown += 1
            only = part.kind
        }
        return Part(text: out, kind: shown == 1 ? only : .none)
    }

    static func limitsKind(_ base: Part) -> Kind {
        if base.kind == .function { return .function }
        let scalars = base.text.unicodeScalars
        return scalars.count == 1 && scalars.first.map(limits.contains) == true ? .spaced : .none
    }

    /// A symbol's text, without the invisible operators MathML puts between symbols.
    static func token(_ node: ReaderHTML.Node) -> String {
        let raw = raw(node).unicodeScalars.filter { !(0x2061...0x2064).contains($0.value) && $0.value != 0x200B }
        return collapsed(String(String.UnicodeScalarView(raw)))
    }

    static func raw(_ node: ReaderHTML.Node) -> String {
        node.name == "#text" ? HTMLText.decodeEntities(node.text) : node.children.map(raw).joined()
    }

    static func attribute(_ node: ReaderHTML.Node, _ name: String) -> String {
        node.attributes[name]?.lowercased() ?? ""
    }

    static func grouped(_ text: String) -> String {
        text.unicodeScalars.count > 1 && text.unicodeScalars.contains(where: { " +−-·×/=".unicodeScalars.contains($0) })
            ? "(" + text + ")" : text
    }

    /// Raised or lowered where Unicode has every character of it, else "^(…)" or "_(…)".
    static func script(_ text: String, up: Bool) -> String {
        let text = String(String.UnicodeScalarView(text.unicodeScalars.filter { !$0.properties.isWhitespace }))
        guard !text.isEmpty else { return "" }
        let table = up ? MathText.superscripts : MathText.subscripts
        let scalars = Array(text.unicodeScalars)
        let mapped = scalars.compactMap { table[Character($0)] }
        if mapped.count == scalars.count { return String(mapped) }
        if up, scalars.allSatisfy({ $0 == "′" || $0 == "″" }) { return text }
        return (up ? "^" : "_") + (scalars.count == 1 ? text : "(" + text + ")")
    }

    static func collapsed(_ text: String) -> String {
        text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
