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

    @Test func englishIsNotTreatedAsUnspaced() {
        #expect(!TextFragment.isUnspaced("Attachment quality (Main & Cassidy, 1988)"))
        #expect(TextFragment.isUnspaced("依恋质量为什么能预测后期发展（Bowlby, 1980）"))
    }
}
