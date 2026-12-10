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
@testable import Extraction

/// A scan's text reads as the book does: paragraphs, whole words, no running heads (§3.1 B5, B6).
struct PageTextLayoutTests {
    static func page(_ text: [String], number: String? = nil, printedLines: Int? = nil) -> BookTranscript.Page {
        let lines = (0..<(printedLines ?? text.count)).map { index in
            BookTranscript.Line(text: "", top: Double(index) * 0.04, left: 0.1, right: 0.9, height: 0.02, confidence: 1)
        }
        return BookTranscript.Page(number: number, text: text, lines: lines)
    }

    static let prose = [
        "The mind is a machine for jumping to conclu-",
        "sions. It does so quickly and without any ef-",
        "fort, and it is mostly right.",
        "But not always. A well-known example is the",
        "bat and the ball, which most people get well-",
        "known answers to wrong.",
    ]

    static let laidOut = """
        The mind is a machine for jumping to conclusions. It does so quickly and without any effort, and it is mostly right.

        But not always. A well-known example is the bat and the ball, which most people get well-known answers to wrong.
        """

    /// Lines join into paragraphs; a paragraph ends on a short line that ends a sentence.
    /// A split word is made whole where the dictionary knows it, and kept hyphenated where not.
    @Test func linesJoinIntoParagraphsAndSplitWordsAreMadeWhole() {
        let transcript = BookTranscript(pages: [Self.page(Self.prose)])
        #expect(PageTextLayout.text(of: transcript, knownWords: ["conclusions", "effort"]) == Self.laidOut)
        // With no dictionary: whole, unless the scan has the word hyphenated within a line.
        #expect(PageTextLayout.text(of: transcript) == Self.laidOut)
    }

    @Test func theSplitWordsAreThoseToLookUp() {
        let transcript = BookTranscript(pages: [Self.page(Self.prose), Self.page(["Live Text ran infor- mation together."], printedLines: 3)])
        #expect(PageTextLayout.splitWords(in: transcript) == ["conclusions", "effort", "wellknown", "information"])
    }

    /// The running head repeated on each page and the page numbers are left out; a
    /// paragraph runs on over the page's turn.
    @Test func runningHeadsAndNumbersAreLeftOut() {
        let transcript = BookTranscript(pages: [
            Self.page(["42  THINKING, FAST AND SLOW", "System 1 runs automatically and quickly, with", "little or no effort and no sense of voluntary"], number: "42"),
            Self.page(["THINKING, FAST AND SLOW", "control. System 2 allocates attention to the", "effortful mental activities that demand it.", "43"], number: "43"),
        ])
        #expect(PageTextLayout.text(of: transcript) == """
            System 1 runs automatically and quickly, with little or no effort and no sense of voluntary control. \
            System 2 allocates attention to the effortful mental activities that demand it.
            """)
    }

    /// One page: its number at the foot, or its running head with the number, is left out.
    @Test func onePagesNumberIsLeftOut() {
        #expect(PageTextLayout.text(of: BookTranscript(pages: [Self.page(["Some text here.", "42"], number: "42")])) == "Some text here.")
        #expect(PageTextLayout.text(of: BookTranscript(pages: [Self.page(["xii  PREFACE", "This book began as notes."], number: "xii")]))
            == "This book began as notes.")
    }

    /// Chinese lines join without a space; the running head with its chapter and number is left out.
    @Test func chineseLinesJoinWithoutASpace() {
        let transcript = BookTranscript(pages: [Self.page([
            "依恋 第5章 193",
            "成年人的依恋关系与童年时期的经历有着密切的联",
            "系，这一点已经被许多研究所证实。",
            "研究者发现，安全型依恋的成年人更容易建立稳定",
            "的亲密关系。",
        ], number: "193")])
        #expect(PageTextLayout.text(of: transcript) == """
            成年人的依恋关系与童年时期的经历有着密切的联系，这一点已经被许多研究所证实。

            研究者发现，安全型依恋的成年人更容易建立稳定的亲密关系。
            """)
    }

    /// Headings stand apart; a hyphenated word the dictionary doesn't know joined keeps its hyphen.
    @Test func headingsStandApart() {
        let transcript = BookTranscript(pages: [Self.page([
            "CHAPTER 4",
            "The Lazy Controller",
            "I spend a few months each year in Berkeley, and",
            "one of my great pleasures there is a daily four-",
            "mile walk on a marked path in the hills.",
        ])])
        #expect(PageTextLayout.text(of: transcript, knownWords: []) == """
            CHAPTER 4

            The Lazy Controller

            I spend a few months each year in Berkeley, and one of my great pleasures there is a daily four-mile walk on a marked path in the hills.
            """)
    }

    /// Live Text read each paragraph as one line: each is a paragraph, its split words made whole.
    @Test func paragraphsReadAsOneLineStayParagraphs() {
        let transcript = BookTranscript(pages: [Self.page(["The first para- graph is here.", "The second one."], printedLines: 8)])
        #expect(PageTextLayout.text(of: transcript, knownWords: ["paragraph"]) == "The first paragraph is here.\n\nThe second one.")
    }

    @Test func noWordsNoText() {
        #expect(PageTextLayout.text(of: BookTranscript(pages: [Self.page([" "]), Self.page([])])) == nil)
    }
}
