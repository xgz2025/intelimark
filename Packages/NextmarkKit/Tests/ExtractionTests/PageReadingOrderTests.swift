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

/// A book page's lines are read column by column, as the page is read (§3.1 B3).
struct PageReadingOrderTests {
    typealias Line = PagePictureReader.Line

    static func line(_ text: String, top: Double, left: Double, right: Double) -> Line {
        Line(text: text, height: 0.02, top: top, left: left, right: right)
    }

    /// A column of lines, one under the other.
    static func column(_ name: String, count: Int, from top: Double, left: Double, right: Double) -> [Line] {
        (0..<count).map { line("\(name)\($0 + 1)", top: top + Double($0) * 0.04, left: left, right: right) }
    }

    @Test func twoColumnsAreReadOneAfterTheOther() {
        let left = Self.column("L", count: 8, from: 0.1, left: 0.08, right: 0.47)
        let right = Self.column("R", count: 8, from: 0.1, left: 0.53, right: 0.92)
        // As a text reader might hand them back: row by row, across the columns.
        let interleaved = zip(left, right).flatMap { [$0, $1] }
        let read = PagePictureReader.readingOrder(interleaved).map(\.text)
        #expect(read == left.map(\.text) + right.map(\.text))
    }

    /// A title across both columns comes first; the page number across the foot, last.
    @Test func aLineAcrossTheColumnsStaysWhereItIs() {
        let title = Self.line("Chapter 3: Attachment", top: 0.04, left: 0.2, right: 0.8)
        let left = Self.column("L", count: 6, from: 0.12, left: 0.08, right: 0.47)
        let right = Self.column("R", count: 6, from: 0.12, left: 0.53, right: 0.92)
        let foot = Self.line("— 193 —", top: 0.95, left: 0.45, right: 0.55)
        let read = PagePictureReader.readingOrder([foot] + right + left + [title]).map(\.text)
        #expect(read == [title.text] + left.map(\.text) + right.map(\.text) + [foot.text])
    }

    /// A chapter's last column may have only two lines; the page number centred under the
    /// columns is read after both.
    @Test func aShortLastColumnIsReadAfterTheFirst() {
        let head = Self.line("Head", top: 0.04, left: 0.3, right: 0.7)
        let left = Self.column("L", count: 20, from: 0.1, left: 0.097, right: 0.48)
        let right = Self.column("R", count: 2, from: 0.1, left: 0.52, right: 0.903)
        let number = Self.line("43", top: 0.95, left: 0.49, right: 0.51)
        let read = PagePictureReader.readingOrder([head] + zip(left, right).flatMap { [$0, $1] } + left.dropFirst(2) + [number]).map(\.text)
        #expect(read == ["Head"] + left.map(\.text) + right.map(\.text) + ["43"])
    }

    /// On a tilted page the columns lean: the foot of the left column ends a little past
    /// where the top of the right one starts, and is still read with its column.
    @Test func leaningColumnsAreReadInOrder() {
        let left = (0..<24).map { index in
            let top = 0.12 + Double(index) * 0.032
            return Self.line("L\(index + 1)", top: top, left: 0.08 + top * 0.03, right: 0.465 + top * 0.035)
        }
        let right = [
            Self.line("R1", top: 0.106, left: 0.492, right: 0.890),
            Self.line("R2", top: 0.131, left: 0.494, right: 0.892),
            Self.line("R3", top: 0.161, left: 0.503, right: 0.641),
        ]
        let number = Self.line("42", top: 0.942, left: 0.503, right: 0.528)
        let read = PagePictureReader.readingOrder(left + right + [number]).map(\.text)
        #expect(read == left.map(\.text) + right.map(\.text) + ["42"])
    }

    /// An open book photographed whole: the left page, then the right.
    @Test func aSpreadIsReadPageByPage() {
        let leftPage = Self.column("A", count: 10, from: 0.08, left: 0.04, right: 0.46) + [Self.line("42", top: 0.94, left: 0.24, right: 0.27)]
        let rightPage = Self.column("B", count: 10, from: 0.08, left: 0.54, right: 0.96) + [Self.line("43", top: 0.94, left: 0.74, right: 0.77)]
        let read = PagePictureReader.readingOrder((leftPage + rightPage).shuffled()).map(\.text)
        #expect(read == leftPage.map(\.text) + rightPage.map(\.text))
    }

    /// One column stays top to bottom, short lines and a centred number included.
    @Test func oneColumnIsReadTopToBottom() {
        var lines = Self.column("P", count: 12, from: 0.1, left: 0.1, right: 0.9)
        lines[4].right = 0.35
        lines[9].right = 0.42
        lines.append(Self.line("Section break", top: 0.62, left: 0.4, right: 0.6))
        lines.append(Self.line("42", top: 0.95, left: 0.48, right: 0.52))
        let read = PagePictureReader.readingOrder(lines.shuffled()).map(\.text)
        #expect(read == lines.sorted { $0.top < $1.top }.map(\.text))
        #expect(PagePictureReader.gutter(of: lines) == nil)
    }

    /// A number beside its heading, on one row, reads left to right.
    @Test func linesOnOneRowReadLeftToRight() {
        let lines = [
            Self.line("Attachment", top: 0.101, left: 0.2, right: 0.6),
            Self.line("3", top: 0.1, left: 0.1, right: 0.15),
            Self.line("text", top: 0.2, left: 0.1, right: 0.9),
        ]
        #expect(PagePictureReader.readingOrder(lines).map(\.text) == ["3", "Attachment", "text"])
    }

    /// Lines with no place across (0 and 0) are read top to bottom, as before.
    @Test func linesWithoutPlacesAreReadTopToBottom() {
        let lines = (0..<8).reversed().map { Line(text: "\($0)", height: 0.02, top: Double($0) * 0.1) }
        #expect(PagePictureReader.readingOrder(lines).map(\.text) == (0..<8).map { "\($0)" })
    }

    /// A scan's text comes from the pages as read when it was scanned, every page, not
    /// from the PDF's unseen text layer.
    @Test func aBookScanIsReadFromItsTranscript() async throws {
        let directory = try Fixtures.temporaryDirectory()
        let pdf = directory.appending(path: "0-Thinking · pp. 41–42.pdf")
        try Data("%PDF-1.4".utf8).write(to: pdf)
        let pages = directory.appending(path: "1-pages.json")
        let transcript = BookTranscript(pages: [
            BookTranscript.Page(number: "41", text: ["The first page."], lines: []),
            BookTranscript.Page(number: "42", text: ["The second page."], lines: []),
        ])
        try transcript.encoded().write(to: pages)
        let extractor = ItemExtractor(fetcher: FakeFetcher.html(""), imageAnalyzer: nil)
        let extraction = try await extractor.extract(ExtractionInput(
            kind: .pdf, files: [LocalFile(url: pdf, contentType: "com.adobe.pdf")], transcript: pages
        ))
        #expect(extraction.contentText == "The first page.\n\nThe second page.")
    }
}
