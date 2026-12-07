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

/// A book scan's text exported (§3.2): its structure, Markdown, and the reading PDF.
struct ReadingExportTests {
    static func page(_ text: [String], number: String?) -> BookTranscript.Page {
        BookTranscript.Page(number: number, text: text, lines: [])
    }

    static let transcript = BookTranscript(pages: [
        page(["42  THINKING, FAST AND SLOW", "CHAPTER 4", "The Lazy Controller",
              "System 1 runs automatically and quickly, with little or no",
              "effort and no sense of voluntary control. It is fast and it is",
              "usually right, which is why we trust it."], number: "42"),
        page(["THINKING, FAST AND SLOW", "System 2 allocates attention to the effortful",
              "mental activities that demand it, including com-", "plex computations.", "43"], number: "43"),
    ], book: "Thinking, Fast and Slow", author: "A. Writer")

    static var document: ReadingDocument {
        ReadingDocument(
            title: "Thinking, Fast and Slow — pp. 42–43", book: "Thinking, Fast and Slow", author: "A. Writer",
            subtitle: "Pages 42–43 · Scanned 7 Dec 2026", subject: "Text of pages 42–43, scanned 7 December 2026",
            keywords: ["Thinking, Fast and Slow", "A. Writer"], note: "For the reading group.",
            text: PageTextLayout.layout(of: transcript, knownWords: ["complex"]),
            pageLabels: [0: "p. 42", 1: "p. 43"], highlights: ["allocates attention", "not in the text"]
        )
    }

    @Test func theLayoutKnowsHeadingsAndWherePagesBegin() {
        let text = PageTextLayout.layout(of: Self.transcript, knownWords: ["complex"])
        #expect(text.paragraphs.map(\.isHeading) == [true, true, false, false])
        #expect(text.paragraphs.map(\.text) == [
            "CHAPTER 4",
            "The Lazy Controller",
            "System 1 runs automatically and quickly, with little or no effort and no sense of voluntary control. It is fast and it is usually right, which is why we trust it.",
            "System 2 allocates attention to the effortful mental activities that demand it, including complex computations.",
        ])
        // Page 42 begins with the chapter's heading; page 43 with its paragraph.
        #expect(text.paragraphs[0].pageStarts == [.init(offset: 0, page: 0, number: "42")])
        #expect(text.paragraphs[3].pageStarts == [.init(offset: 0, page: 1, number: "43")])
        #expect(PageTextLayout.text(of: Self.transcript, knownWords: ["complex"]) == text.text)
    }

    /// A page that begins mid-paragraph is marked there, its label found for a highlight.
    @Test func aPageBeginningMidParagraphIsMarkedThere() {
        let transcript = BookTranscript(pages: [
            Self.page(["The first line of a long paragraph that runs", "on to the next page without ending"], number: "9"),
            Self.page(["here, where it finally stops."], number: "10"),
        ])
        let text = PageTextLayout.layout(of: transcript)
        #expect(text.paragraphs.count == 1)
        let starts = text.paragraphs[0].pageStarts
        #expect(starts.map(\.number) == ["9", "10"])
        let paragraph = text.paragraphs[0].text
        let offset = paragraph.distance(from: paragraph.startIndex, to: paragraph.range(of: "here,")!.lowerBound)
        #expect(starts[1].offset == offset)
        let document = ReadingDocument(title: "B", book: "B", subtitle: "", subject: "", text: text, pageLabels: [0: "p. 9", 1: "p. 10"])
        #expect(document.pageLabel(ofQuote: "finally stops") == "p. 10")
        #expect(document.pageLabel(ofQuote: "long paragraph") == "p. 9")
        #expect(document.pageLabel(ofQuote: "nowhere") == nil)
        #expect(ReadingMarkdown.markdown(of: document).contains("without ending [p. 10] here, where"))
    }

    @Test func markdownHasTheBookItsHeadingsPagesAndHighlights() {
        #expect(ReadingMarkdown.markdown(of: Self.document) == """
            # Thinking, Fast and Slow

            *A. Writer*

            Pages 42–43 · Scanned 7 Dec 2026

            > For the reading group.

            ## [p. 42] CHAPTER 4

            ## The Lazy Controller

            System 1 runs automatically and quickly, with little or no effort and no sense of voluntary control. It is fast and it is usually right, which is why we trust it.

            [p. 43] System 2 allocates attention to the effortful mental activities that demand it, including complex computations.

            ## Your highlights

            - “allocates attention” — p. 43
            - “not in the text”

            """)
    }

    @Test func markdownMarksPagesBetweenWordsAndCharacters() {
        #expect(ReadingMarkdown.marking("one two three", at: 4, with: "[p. 2]") == "one [p. 2] two three")
        // Inside a word split over the page's turn: after the word.
        #expect(ReadingMarkdown.marking("information is", at: 5, with: "[p. 2]") == "information [p. 2] is")
        #expect(ReadingMarkdown.marking("成年人的依恋", at: 3, with: "[p. 2]") == "成年人[p. 2]的依恋")
        // A paragraph that would read as a list's item stays words.
        #expect(ReadingMarkdown.escapedBlock("1. Not a list") == "1\\. Not a list")
        #expect(ReadingMarkdown.escapedBlock("- not a list") == "\\- not a list")
    }

    #if canImport(PDFKit) && canImport(AppKit)
    @Test func theReadingPDFIsTextWithBookmarksAndDetails() throws {
        let data = try #require(ReadingPDF.render(Self.document))
        let pdf = try #require(PDFDocument(data: data))
        #expect(pdf.pageCount >= 1)
        let bounds = try #require(pdf.page(at: 0)).bounds(for: .mediaBox)
        #expect(abs(bounds.width - 419.53) < 1 && abs(bounds.height - 595.28) < 1)
        let words = (pdf.string ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(words.contains("The Lazy Controller"))
        #expect(words.contains("including complex computations."))
        #expect(words.contains("For the reading group."))
        #expect(words.contains("Your highlights"))
        let outline = try #require(pdf.outlineRoot)
        #expect((0..<outline.numberOfChildren).compactMap { outline.child(at: $0)?.label } == ["p. 42", "p. 43"])
        let attributes = pdf.documentAttributes ?? [:]
        #expect(attributes[PDFDocumentAttribute.titleAttribute] as? String == "Thinking, Fast and Slow — pp. 42–43")
        #expect(attributes[PDFDocumentAttribute.authorAttribute] as? String == "A. Writer")
        #expect(attributes[PDFDocumentAttribute.creatorAttribute] as? String == "Laterwise")
    }

    /// A long scan runs over several pages, each numbered "n / total".
    @Test func aLongScanRunsOverPages() throws {
        let line = "A line of a long book page that goes on and on to fill the page with words"
        let names = ["one", "two", "three", "four", "five", "six"]
        // Each page's first and last lines its own: a line repeated at every page's head is a running head.
        let pages = names.enumerated().map { index, name in
            Self.page(["Here begins the page called \(name)."] + Array(repeating: line, count: 30) + ["This is where page \(name) ends."],
                      number: "\(index + 1)")
        }
        let text = PageTextLayout.layout(of: BookTranscript(pages: pages))
        let document = ReadingDocument(title: "Long", book: "Long", subtitle: "Pages 1–6", subject: "", text: text,
                                       pageLabels: Dictionary(uniqueKeysWithValues: (0..<6).map { ($0, "p. \($0 + 1)") }))
        let data = try #require(ReadingPDF.render(document))
        let pdf = try #require(PDFDocument(data: data))
        #expect(pdf.pageCount > 3)
        #expect(pdf.page(at: 1)?.string?.contains("2 / \(pdf.pageCount)") == true)
        let words = (pdf.string ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(words.contains("This is where page six ends."))
        #expect(pdf.outlineRoot?.numberOfChildren == 6)
    }
    #endif
}

#if canImport(PDFKit)
import PDFKit
#endif
