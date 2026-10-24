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
    }

    @Test func aYearOrAFigureIsNoPageNumber() {
        #expect(BookPage.pageNumber(in: ["Published in", "2026"]) == nil)
        #expect(BookPage.pageNumber(in: ["It cost 42 dollars", "and more"]) == nil)
        #expect(BookPage.pageNumber(in: []) == nil)
    }
}
