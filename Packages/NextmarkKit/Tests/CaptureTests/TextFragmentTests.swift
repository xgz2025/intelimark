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
import Testing
import Model
@testable import Capture

struct TextFragmentTests {
    let page = URL(string: "https://example.com/article")!

    @Test func shortQuoteIsEncodedInFull() {
        let url = TextFragment.url(for: page, quote: TextQuote(exact: "hello  world"))
        #expect(url?.absoluteString == "https://example.com/article#:~:text=hello%20world")
    }

    @Test func contextBecomesPrefixAndSuffix() {
        let quote = TextQuote(exact: "the quick fox", prefix: "and then", suffix: "jumped over it all")
        let url = TextFragment.url(for: page, quote: quote)
        #expect(url?.absoluteString == "https://example.com/article#:~:text=and%20then-,the%20quick%20fox,-jumped%20over%20it")
    }

    @Test func longQuoteUsesStartAndEnd() {
        let quote = TextQuote(exact: "one two three four five six seven eight nine ten")
        let url = TextFragment.url(for: page, quote: quote)
        #expect(url?.absoluteString == "https://example.com/article#:~:text=one%20two%20three%20four,seven%20eight%20nine%20ten")
    }

    @Test func directiveSyntaxCharactersAreEscaped() {
        let url = TextFragment.url(for: page, quote: TextQuote(exact: "a-b, c&d"))
        #expect(url?.absoluteString == "https://example.com/article#:~:text=a%2Db%2C%20c%26d")
    }

    @Test func keepsExistingFragmentAndReplacesExistingDirective() {
        let withFragment = URL(string: "https://example.com/a#section:~:text=old")!
        let url = TextFragment.url(for: withFragment, quote: TextQuote(exact: "new"))
        #expect(url?.absoluteString == "https://example.com/a#section:~:text=new")
    }

    @Test func emptyQuoteHasNoFragment() {
        #expect(TextFragment.url(for: page, quote: TextQuote(exact: "   ")) == nil)
    }

    /// The text a fragment asks for, decoded: what the browser looks for.
    func directive(_ url: URL?) -> String? {
        url?.absoluteString.components(separatedBy: ":~:text=").last?.removingPercentEncoding
    }

    @Test func aChineseQuoteWidensToTheWordsAroundIt() {
        // Selected from inside a word: widened back to the comma before it, and on to the
        // bracket after it, where words always end.
        let quote = TextQuote(exact: "同步性对话", prefix: "而且，表现出", suffix: "（Oppenheim, 2007）")
        #expect(directive(TextFragment.url(for: page, quote: quote)) == "表现出同步性对话")
    }

    @Test func aLongChineseQuoteIsMatchedByItsFirstAndLastClauses() {
        let quote = TextQuote(
            exact: "儿童早期的依恋特征可能在未来很多年里都会对他们产生直接或间接的影响。其中一个原因是，随着时间的推移，依恋关系通常趋于稳定",
            prefix: "所以，", suffix: "。在中产阶级样本中"
        )
        #expect(directive(TextFragment.url(for: page, quote: quote)) == "儿童早期的依恋特征可能在未来很多年里都会对他们产生直接或间接的影响,依恋关系通常趋于稳定")
    }

    /// A section with its heading and list items: each term inside one block, starting
    /// after a heading that's found in the page's contents first.
    @Test func aSelectionOverBlocksStartsAndEndsInsideThem() {
        let section = TextQuote(exact: "Features\nUnified memory for arrays shared by the CPU and GPU.\nLazy computation of graphs.")
        #expect(directive(TextFragment.url(for: page, quote: section)) == "Unified memory for arrays,Lazy computation of graphs.")

        let paragraphs = TextQuote(exact: "the quick brown fox\njumps over the lazy dog", prefix: "and then", suffix: "Later on")
        #expect(directive(TextFragment.url(for: page, quote: paragraphs)) == "and then-,the quick brown fox,over the lazy dog,-Later on")

        let chinese = TextQuote(exact: "第一章\n儿童早期的依恋特征可能影响未来。\n依恋关系通常趋于稳定", suffix: "。在中产")
        #expect(directive(TextFragment.url(for: page, quote: chinese)) == "儿童早期的依恋特征可能影响未来,依恋关系通常趋于稳定")
    }

    /// A formula is never in the link: a page draws it as MathML, which Safari's search
    /// doesn't match as written, and looking for it in a long paper took minutes. Plain
    /// words of the highlight, or just before it, stand in, so the page opens beside it.
    @Test func aFormulaIsLookedForByThePlainWordsBesideIt() {
        let formula = TextQuote(exact: "n = O(H²/ϵ² (Δ + log 1/δ))", prefix: "Under these conditions we show that", suffix: "samples suffice.")
        #expect(directive(TextFragment.url(for: page, quote: formula)) == "Under these conditions we show that")

        // As Safari once copied one, a symbol per line: the words inside it.
        let perLine = TextQuote(exact: "bounded by\nΔ\n, we show that\nn\n=\nO\n(\nH\n2", prefix: "When the gap is")
        #expect(directive(TextFragment.url(for: page, quote: perLine)) == "we show that")

        // Words before and after it, with the formula's context trimmed to plain words.
        let sentence = TextQuote(exact: "the bound holds for every sample size n ≥ 1 in our setting", prefix: "where ∑ x and we see that", suffix: "as before")
        #expect(directive(TextFragment.url(for: page, quote: sentence)) == "we see that-,the bound holds for every sample size")

        // Chinese with a formula in it: the longest plain clause.
        let chinese = TextQuote(exact: "设函数f满足∀ε>0，存在δ使得结论成立")
        #expect(directive(TextFragment.url(for: page, quote: chinese)) == "设函数f满足")

        // Nothing plain to look for: no link to it.
        #expect(TextFragment.url(for: page, quote: TextQuote(exact: "∑ᵢ xᵢ ≤ ε")) == nil)
        #expect(TextFragment.url(for: page, quote: TextQuote(exact: "x")) == nil)
        for quote in [formula, perLine, sentence] {
            let link = TextFragment.url(for: page, quote: quote)?.absoluteString ?? ""
            #expect(!link.contains("%CE%") && !link.contains("%E2%88") && !link.contains("%C2%B2"))
        }
    }

    /// Words that look like math but are prose stay in the link as they are.
    @Test func greekWordsAndTrademarksAreNotFormulas() {
        #expect(directive(TextFragment.url(for: page, quote: TextQuote(exact: "ο λόγος της ζωής"))) == "ο λόγος της ζωής")
        #expect(directive(TextFragment.url(for: page, quote: TextQuote(exact: "the new Apple™ Watch → strap"))) == "the new Apple™ Watch → strap")
        #expect(HighlightText.hasFormula("where α is small"))
        #expect(!HighlightText.hasFormula("Room at 20 ℃, No. 5"))
    }

    /// Safari looks for every quote in a link before it shows the page: five at most, the
    /// chosen one first. One with nothing to look for opens the page at its top, never at
    /// another highlight.
    @Test func aLinkNamesAtMostFiveQuotes() throws {
        let quotes = (0..<9).map { TextQuote(exact: "Passage number \($0) of this page.") }
        let link = try #require(TextFragment.url(for: page, quotes: quotes)).absoluteString
        #expect(link.components(separatedBy: "text=").count - 1 == 5)
        #expect(link.contains("text=Passage%20number%200%20"))

        let formulaFirst = [TextQuote(exact: "∑ᵢ xᵢ ≤ ε")] + quotes
        #expect(TextFragment.url(for: page, quotes: formulaFirst)?.absoluteString == "https://example.com/article")

        // A link saved with an older directive (a formula's) is never opened as it was.
        let saved = URL(string: "https://example.com/article#:~:text=n,%CE%B4")!
        #expect(TextFragment.url(for: saved, quotes: formulaFirst)?.absoluteString == "https://example.com/article")
        #expect(TextFragment.withoutDirective(saved).absoluteString == "https://example.com/article")
        #expect(TextFragment.withoutDirective(URL(string: "https://example.com/a#part")!).absoluteString == "https://example.com/a#part")
    }

    @Test func englishIsNotTreatedAsUnspaced() {
        #expect(!TextFragment.isUnspaced("Attachment quality (Main & Cassidy, 1988)"))
        #expect(TextFragment.isUnspaced("依恋质量为什么能预测后期发展（Bowlby, 1980）"))
    }
}
