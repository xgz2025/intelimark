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

struct BookPageTests {
    @Test func aPagesNumberIsReadFromItsEdges() {
        #expect(BookPage.pageNumber(in: ["CHAPTER 4", "The mind is a machine for jumping", "to conclusions.", "42"]) == "42")
        #expect(BookPage.pageNumber(in: ["— 117 —", "Some text", "more text"]) == "117")
        #expect(BookPage.pageNumber(in: ["正文第一行", "正文第二行", "第 88 页"]) == "88")
        #expect(BookPage.pageNumber(in: ["Page 9", "text"]) == "9")
        // A running head with its chapter: the number after it.
        #expect(BookPage.pageNumber(in: ["依恋 第5章 193", "同步性对话（Oppenheim, Koren-Kaire, & Sagi-Schwartz, 2007）", "正文"]) == "193")
        #expect(BookPage.pageNumber(in: ["Chapter 12", "text", "more text"]) == nil)
    }

    /// A front matter's pages are numbered in roman numerals.
    @Test func romanPageNumbersAreRead() {
        #expect(BookPage.pageNumber(in: ["PREFACE", "This book began", "as a set of notes.", "xii"]) == "xii")
        #expect(BookPage.pageNumber(in: ["— iv —", "Contents", "1. Two Systems"]) == "iv")
        #expect(BookPage.pageNumber(in: ["text", "more text", "p. ix"]) == "ix")
        #expect(BookPage.pageNumber(in: ["text", "more text", "XIV"]) == "XIV")
        #expect(BookPage.pageNumber(in: ["xv  INTRODUCTION", "text", "more text"]) == "xv")
        #expect(BookPage.pageNumber(in: ["INTRODUCTION  xvi", "text", "more text"]) == "xvi")
    }

    @Test func wordsAndChapterNumbersAreNoRomanPageNumbers() {
        // Capitals at the head are a chapter's number, not the page's.
        #expect(BookPage.pageNumber(in: ["IV", "The Lazy Controller", "text"]) == nil)
        // Not numerals as they're written, or a word read wrong.
        #expect(BookPage.pageNumber(in: ["text", "more text", "mix"]) == nil)
        #expect(BookPage.pageNumber(in: ["text", "more text", "vx"]) == nil)
        #expect(BookPage.pageNumber(in: ["text", "more text", "Xii"]) == nil)
        #expect(BookPage.pageNumber(in: ["text", "more text", "civil"]) == nil)
    }

    @Test func aYearOrAFigureIsNoPageNumber() {
        #expect(BookPage.pageNumber(in: ["Published in", "2026"]) == nil)
        #expect(BookPage.pageNumber(in: ["It cost 42 dollars", "and more"]) == nil)
        #expect(BookPage.pageNumber(in: []) == nil)
    }
}
