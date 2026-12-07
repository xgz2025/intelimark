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

/// A scan's words are laid in its PDF under the printed lines they're on (§3.1 B4).
struct PageTextPlacementTests {
    typealias Line = PagePictureReader.Line

    static func line(_ text: String, top: Double, left: Double = 0.1, right: Double) -> Line {
        Line(text: text, height: 0.02, top: top, left: left, right: right)
    }

    static let printed = [
        line("The mind is a machine", top: 0.1, right: 0.9),
        line("for jumping to", top: 0.15, right: 0.6),
        line("conclusions.", top: 0.2, right: 0.5),
    ]

    static func summary(_ lines: [Line]?) -> [String] {
        (lines ?? []).map { "\($0.text) @\($0.top) \(String(format: "%.3f", $0.left))–\(String(format: "%.3f", $0.right))" }
    }

    @Test func linesThatAgreeKeepTheirPlaces() {
        let placed = PageTextPlacement.place(["The mind is a machine", "for jumping to", "conclusions."], on: Self.printed)
        #expect(Self.summary(placed) == Self.summary(Self.printed))
    }

    /// Live Text reads a paragraph as one line: it's laid over the lines it's printed on.
    @Test func aParagraphIsLaidOverItsLines() {
        let placed = PageTextPlacement.place(["The mind is a machine for jumping to conclusions."], on: Self.printed)
        #expect(Self.summary(placed) == Self.summary(Self.printed))
    }

    /// The document reader's misreadings don't move the words.
    @Test func misreadingsDontMoveTheWords() {
        let misread = [
            Self.line("Tbe mind is a rnachine", top: 0.1, right: 0.9),
            Self.line("for jumplng to", top: 0.15, right: 0.6),
            Self.line("conclusions.", top: 0.2, right: 0.5),
        ]
        let placed = PageTextPlacement.place(["The mind is a machine for jumping to conclusions."], on: misread)
        #expect(placed?.map(\.text) == ["The mind is a machine", "for jumping to", "conclusions."])
        #expect(placed?.map(\.top) == [0.1, 0.15, 0.2])
    }

    /// Two lines of words read off one printed line share it, side by side.
    @Test func twoLinesOfWordsShareTheirPrintedLine() throws {
        let placed = try #require(PageTextPlacement.place(
            ["Chapter 3", "The Lazy Controller"], on: [Self.line("Chapter 3   The Lazy Controller", top: 0.1, right: 0.9)]
        ))
        #expect(placed.map(\.text) == ["Chapter 3", "The Lazy Controller"])
        #expect(abs(placed[0].left - 0.1) < 0.001)
        #expect(abs(placed[0].right - placed[1].left) < 0.001)
        #expect(placed[0].right < 0.5)
        #expect(abs(placed[1].right - 0.9) < 0.001)
    }

    /// A running head the words leave out takes none of them.
    @Test func aLineTheWordsLeaveOutTakesNone() {
        let placed = PageTextPlacement.place(
            ["The mind is a machine for jumping to conclusions."],
            on: [Self.line("THINKING, FAST AND SLOW", top: 0.03, left: 0.3, right: 0.7)] + Self.printed
        )
        #expect(Self.summary(placed) == Self.summary(Self.printed))
    }

    /// A paragraph's last word, alone on its line, stays there.
    @Test func aShortLastLineKeepsItsWord() {
        let placed = PageTextPlacement.place(
            ["It does so quickly and without effort, and it is right about it."],
            on: [
                Self.line("It does so quickly and without effort, and it is right about", top: 0.1, right: 0.9),
                Self.line("it.", top: 0.15, right: 0.14),
            ]
        )
        #expect(placed?.map(\.text) == ["It does so quickly and without effort, and it is right about", "it."])
        #expect(placed?.map(\.top) == [0.1, 0.15])
    }

    @Test func chineseIsLaidOverItsLines() {
        let placed = PageTextPlacement.place(
            ["成年人的依恋关系与童年时期的经历有着密切的联系，这一点已经被许多研究所证实。"],
            on: [
                Self.line("成年人的依恋关系与童年时期的经历有着密切的联", top: 0.1, right: 0.9),
                Self.line("系，这一点已经被许多研究所证实。", top: 0.15, right: 0.7),
            ]
        )
        #expect(placed?.map(\.text) == ["成年人的依恋关系与童年时期的经历有着密切的联", "系，这一点已经被许多研究所证实。"])
    }

    /// Readings too far apart to match: the printed lines as the document reader read them.
    @Test func readingsThatDontMatchKeepThePrintedLines() {
        #expect(Self.summary(PageTextPlacement.place(["zzzz qqqq"], on: Self.printed)) == Self.summary(Self.printed))
    }

    /// No line's place known: nothing to lay the words on.
    @Test func noPlacesNoPlacement() {
        #expect(PageTextPlacement.place(["words"], on: [Line(text: "words", height: 0.02, top: 0.1)]) == nil)
        #expect(PageTextPlacement.place([], on: Self.printed) == [])
    }
}
