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
@testable import Integrations

struct BookLookupTests {
    @Test func openLibrarysAnswerGivesTheBook() throws {
        let json = """
            {"ISBN:9780374275631": {"title": "Thinking, Fast and Slow", "authors": [{"name": "Daniel Kahneman"}],
             "publishers": [{"name": "Farrar, Straus and Giroux"}], "publish_date": "October 25, 2011"}}
            """
        let book = try #require(BookLookup.openLibrary(Data(json.utf8), isbn: "9780374275631"))
        #expect(book.title == "Thinking, Fast and Slow")
        #expect(book.byline == "Daniel Kahneman · Farrar, Straus and Giroux, 2011")
        #expect(BookLookup.openLibrary(Data("{}".utf8), isbn: "9780374275631") == nil)
    }

    @Test func googleBooksAnswerGivesTheBook() throws {
        let json = """
            {"totalItems": 1, "items": [{"volumeInfo": {"title": "思考，快与慢", "authors": ["丹尼尔·卡尼曼"],
             "publisher": "中信出版社", "publishedDate": "2012-07"}}]}
            """
        let book = try #require(BookLookup.googleBooks(Data(json.utf8)))
        #expect(book.title == "思考，快与慢")
        #expect(book.authors == ["丹尼尔·卡尼曼"])
        #expect(book.year == "2012")
        #expect(BookLookup.googleBooks(Data(#"{"totalItems": 0}"#.utf8)) == nil)
    }
}
