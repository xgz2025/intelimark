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
#if canImport(JavaScriptCore)
import JavaScriptCore
#endif
import Model
import Testing
@testable import Extraction

/// Formulas on one line, in highlights and in the Reader's copy.
struct MathLineTests {
    /// A bound as arXiv writes it (LaTeXML), with its invisible operators and its TeX.
    static let bound = """
        <math display="inline"><semantics><mrow><mi>n</mi><mo>=</mo><mrow><mi>O</mi><mo>&#8290;</mo><mrow><mo>(</mo>\
        <mrow><mfrac><msup><mi>H</mi><mn>2</mn></msup><msup><mi>ϵ</mi><mn>2</mn></msup></mfrac><mo>&#8290;</mo><mrow><mo>(</mo>\
        <mrow><mi>Δ</mi><mo>+</mo><mrow><mi>log</mi><mo>&#8289;</mo><mfrac><mn>1</mn><mi>δ</mi></mfrac></mrow></mrow><mo>)</mo>\
        </mrow></mrow><mo>)</mo></mrow></mrow></mrow><annotation encoding="application/x-tex">n=O\\left(\\frac{H^2}{\\epsilon^2}\
        \\right)</annotation></semantics></math>
        """
    static let symbols = """
        <math><mrow><mo>−</mo><mi>x</mi><mo>≤</mo><msubsup><mo>∑</mo><mrow><mi>i</mi><mo>=</mo><mn>1</mn></mrow><mi>n</mi>\
        </msubsup><msub><mi>x</mi><mi>i</mi></msub><mo>,</mo><mover><mi>x</mi><mo>^</mo></mover><mo>∈</mo><msup><mi>ℝ</mi>\
        <mi>d</mi></msup><mo>,</mo><msqrt><mrow><mi>a</mi><mo>+</mo><mi>b</mi></mrow></msqrt><mo>,</mo><mi>f</mi>\
        <mo>&#8289;</mo><mrow><mo>(</mo><mi>x</mi><mo>)</mo></mrow><mo>,</mo><msub><mi>W</mi><mtext>max</mtext></msub><mo>,</mo>\
        <msup><mi>W</mi><mo>⊤</mo></msup></mrow></math>
        """
    static let structures = """
        <math display="block"><mrow><mfenced open="[" close="]"><mi>a</mi><mi>b</mi></mfenced><mo>=</mo><mtable><mtr><mtd>\
        <mn>1</mn></mtd><mtd><mn>0</mn></mtd></mtr><mtr><mtd><mn>0</mn></mtd><mtd><mn>1</mn></mtd></mtr></mtable><mo>,</mo>\
        <mroot><mi>y</mi><mn>3</mn></mroot><mo>,</mo><msub><mi>x</mi><mrow><mi>i</mi><mo>,</mo><mi>j</mi></mrow></msub>\
        <mo>,</mo><mfrac><mrow><mi>a</mi><mo>+</mo><mi>b</mi></mrow><mi>c</mi></mfrac></mrow></math>
        """
    static let formulas = [
        (bound, "n = O(H²/ϵ² (Δ + log 1/δ))"),
        (symbols, "−x ≤ ∑ᵢ₌₁ⁿ xᵢ, x̂ ∈ ℝᵈ, √(a + b), f(x), Wₘₐₓ, Wᵀ"),
        (structures, "[a, b] = 1 0; 0 1, √y, x_(i,j), (a + b)/c"),
    ]

    static func formula(_ html: String) throws -> ReaderHTML.Node {
        try #require(ReaderHTML.Node.parse(html).first { $0.name == "math" })
    }

    @Test func aFormulaReadsOnOneLine() throws {
        for (html, line) in Self.formulas {
            #expect(MathLine.line(of: try Self.formula(html)) == line)
        }
    }

    #if canImport(JavaScriptCore)
    /// The page script and the copy's text write a formula alike, or a highlight saved from
    /// a page isn't found in the copy.
    @Test func thePageScriptWritesAFormulaAlike() throws {
        let repository = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let script = try String(contentsOf: repository.appending(path: "Extensions/Shared/Highlights.js"), encoding: .utf8)
        let start = try #require(script.range(of: "// BEGIN laterwiseMathText"))
        let end = try #require(script.range(of: "// END laterwiseMathText"))
        let context: JSContext = JSContext()
        context.evaluateScript(String(script[start.lowerBound..<end.upperBound]))
        context.evaluateScript("""
            function fake(j) {
              if (j.t !== undefined) return { nodeType: 3, data: j.t, childNodes: [] };
              return { nodeType: 1, localName: j.n, childNodes: j.c.map(fake),
                getAttribute: function (k) { return Object.prototype.hasOwnProperty.call(j.a, k) ? j.a[k] : null; } };
            }
            """)
        func tree(_ node: ReaderHTML.Node) -> Any {
            if node.name == "#text" { return ["t": HTMLText.decodeEntities(node.text)] }
            return ["n": node.name, "a": node.attributes, "c": node.children.map(tree)] as [String: Any]
        }
        for (html, line) in Self.formulas {
            let json = try JSONSerialization.data(withJSONObject: tree(try Self.formula(html)))
            let result = context.evaluateScript("laterwiseMathLine(fake(\(String(decoding: json, as: UTF8.self))))")
            #expect(result?.toString() == line)
            #expect(context.exception == nil)
        }
    }

    /// A highlight saved with arXiv's hidden spacing letter ("p" after a bold label), which the
    /// Reader's copy hasn't, is still found there; a few letters off at the ends at most.
    @Test func aHighlightWithAHiddenLetterIsFoundInTheCopy() throws {
        let repository = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let script = try String(contentsOf: repository.appending(path: "Extensions/Shared/Highlights.js"), encoding: .utf8)
        func block(_ name: String) throws -> String {
            let start = try #require(script.range(of: "// BEGIN \(name)"))
            let end = try #require(script.range(of: "// END \(name)"))
            return String(script[start.lowerBound..<end.upperBound])
        }
        let context: JSContext = JSContext()
        context.evaluateScript(try block("laterwiseMathText"))
        context.evaluateScript(try block("laterwiseHighlights"))
        context.evaluateScript("""
            var copy = { text: lettersOf("No infinite-width limit (m → ∞): rejecting NTK, Mean-Field, and μP asymptotics [115, 57, 236], \
            finite-width networks are analyzed directly"), hasFormulas: true };
            function found(exact) { var place = findHighlight(copy, { exact: exact }); return place ? place.start + "-" + place.end : "none"; }
            """)
        func found(_ exact: String) -> String? {
            context.objectForKeyedSubscript("found")?.call(withArguments: [exact])?.toString()
        }
        let start = "Noinfinite-widthlimit".count
        // Saved with the hidden "p": found where its other words are.
        #expect(found("p (m → ∞): rejecting NTK, Mean-Field, and μP asymptotics") == "\(start)-\(start + 45)")
        // As saved now, without it: found as before.
        #expect(found("(m → ∞): rejecting NTK, Mean-Field, and μP asymptotics") == "\(start)-\(start + 45)")
        // Short words, or more than three letters off, aren't guessed at.
        #expect(found("pq (m → ∞): rejec") == "none")
        #expect(found("abcd (m → ∞): rejecting NTK, Mean-Field") == "none")
        #expect(found("rejecting NTK, Mean-Field, and Kernel asymptotics") == "none")
        #expect(context.exception == nil)
    }
    #endif

    /// Refresh Copy keeps a highlight saved with arXiv's hidden letter where it is.
    @Test func theCopyKeepsAHighlightWithAHiddenLetter() {
        let copy = "No infinite-width limit (m → ∞): rejecting NTK, Mean-Field, and μP asymptotics [115, 57, 236]."
        #expect(HighlightRefinder.place(TextQuote(exact: "p (m → ∞): rejecting NTK, Mean-Field, and μP asymptotics"), in: copy) == .found)
        #expect(HighlightRefinder.place(TextQuote(exact: "(m → ∞): rejecting NTK, Mean-Field"), in: copy) == .found)
        #expect(HighlightRefinder.place(TextQuote(exact: "pq (m → ∞): rejec"), in: copy) == .missing)
    }

    /// The Reader's copy has a formula's words as a highlight saved from the page has them.
    @Test func theCopysTextHasFormulasOnOneLine() throws {
        let page = """
            <html><head><title>Noise schedules</title></head><body><article><h1>Noise schedules</h1>
            <p>When the pseudo-dimensions of these function classes are uniformly bounded by \
            <math><semantics><mi>Δ</mi><annotation encoding="application/x-tex">\\Delta</annotation></semantics></math>, \
            we show that \(Self.bound) tuning samples are sufficient to learn a noise schedule whose expected loss is within \
            a small margin of the optimal expected loss, with high probability, across every model we have considered so far.</p>
            <p>The rest of the paper proves the bound, then tests it on images and on audio, where it holds as well as on the \
            small sets the proof was first written for, and closes with what is left open.</p>
            </article></body></html>
            """
        let article = try #require(ReaderHTML.article(fromHTML: page, baseURL: URL(string: "https://arxiv.org/html/2612.11252")!))
        #expect(article.text.contains("bounded by Δ, we show that n = O(H²/ϵ² (Δ + log 1/δ)) tuning samples"))
        #expect(!article.text.contains("frac"))
        // Saved from the page now, and saved before, a symbol per line: both found in it.
        let quote = TextQuote(exact: "we show that n = O(H²/ϵ² (Δ + log 1/δ)) tuning samples")
        #expect(HighlightRefinder.place(quote, in: article.text) == .found)
        let before = TextQuote(exact: "we show that\nn\n=\nO\n\u{2062}\n(\nH\n2\nϵ\n2\n\u{2062}\n(\nΔ\n+\nlog\n\u{2061}\n1\nδ\n)\n)\n tuning samples")
        #expect(HighlightRefinder.place(before, in: article.text) == .found)
        #expect(HighlightRefinder.place(TextQuote(exact: "we show that n = O(K) samples"), in: article.text) == .missing)
    }

    /// A highlight saved a symbol per line is shown on its line.
    @Test func aFormulaSavedASymbolPerLineIsShownOnItsLine() {
        let saved = "When the pseudo-dimensions of these function classes are uniformly bounded by\nΔ\n, we show that\nn\n=\nO\n\n(\nH\n2\n"
            + "ϵ\n2\n\n(\nΔ\n+\nlog\n\n1\nδ\n)\n)\n tuning samples are sufficient"
        #expect(HighlightText.readable(saved)
            == "When the pseudo-dimensions of these function classes are uniformly bounded by Δ, we show that n=O(H2ϵ2(Δ+log1δ)) tuning samples are sufficient")
        // Other words as saved, line breaks too.
        #expect(HighlightText.readable("First line\nSecond line\nThird") == "First line\nSecond line\nThird")
        #expect(HighlightText.readable("n = O(H²/ϵ²)") == "n = O(H²/ϵ²)")
        // A list of short words isn't a formula, in any language.
        #expect(HighlightText.readable("Pick one:\nYes\nNo\nMay\nOK") == "Pick one:\nYes\nNo\nMay\nOK")
        #expect(HighlightText.readable("水果\n苹果\n香蕉\n橘子\n梨") == "水果\n苹果\n香蕉\n橘子\n梨")
        #expect(HighlightText.readable("Steps\n1\n2\n3\n4") == "Steps\n1\n2\n3\n4")
    }
}
