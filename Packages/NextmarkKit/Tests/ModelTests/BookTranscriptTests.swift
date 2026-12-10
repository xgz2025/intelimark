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

struct BookTranscriptTests {
    static func page(_ number: String?, _ text: [String]) -> BookTranscript.Page {
        BookTranscript.Page(number: number, text: text, lines: text.enumerated().map { index, line in
            BookTranscript.Line(text: line, top: 0.1 + Double(index) * 0.05, left: 0.1, right: 0.9, height: 0.02, confidence: 0.9)
        })
    }

    @Test func theTextIsEveryPageInOrder() {
        let transcript = BookTranscript(pages: [
            Self.page("42", ["The mind is a machine", "  for jumping to conclusions.  ", ""]),
            Self.page(nil, []),
            Self.page("43", ["依恋关系"]),
        ])
        #expect(transcript.text == "The mind is a machine\nfor jumping to conclusions.\n\n依恋关系")
        #expect(BookTranscript(pages: [Self.page(nil, [" "])]).text == nil)
    }

    /// A twenty-page scan is kept to its last line: nothing is cut at 30,000 characters.
    @Test func longScansAreNotCutShort() {
        let line = String(repeating: "word ", count: 40)
        let pages = (1...20).map { Self.page("\($0)", Array(repeating: line, count: 12) + ["The end of page \($0)."]) }
        let text = BookTranscript(pages: pages).text ?? ""
        #expect(text.count > 40_000)
        #expect(text.hasSuffix("The end of page 20."))
    }

    @Test func itReadsBackWhatItWrote() throws {
        let transcript = BookTranscript(pages: [Self.page("xii", ["Preface"])])
        #expect(BookTranscript.decoded(from: try transcript.encoded()) == transcript)
        // One of a later version, or not one at all, isn't read.
        var later = transcript
        later.version = BookTranscript.currentVersion + 1
        #expect(BookTranscript.decoded(from: try later.encoded()) == nil)
        #expect(BookTranscript.decoded(from: Data("{}".utf8)) == nil)
    }

    @Test func aTranscriptIsKeptWithItsScan() {
        let pdf = PayloadFile(fileName: "0-Thinking · p. 42.pdf", contentType: "com.adobe.pdf")
        let pages = PayloadFile(fileName: "1-pages.json", contentType: "public.json")
        #expect(BookTranscript.isTranscript(pages, among: [pdf, pages]))
        // A JSON file shared alone, or another one, is a file.
        #expect(!BookTranscript.isTranscript(pages, among: [pages]))
        #expect(!BookTranscript.isTranscript(PayloadFile(fileName: "1-data.json", contentType: "public.json"), among: [pdf]))
        #expect(!BookTranscript.isTranscript(pdf, among: [pdf, pages]))
    }
}
