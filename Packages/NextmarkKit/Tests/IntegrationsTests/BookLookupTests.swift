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

    @Test func doubansPageGivesAChineseBook() throws {
        let html = """
            <html><head>
            <meta property="og:title" content="深度学习入门 &amp; 实践" />
            <meta property="book:author" content="斋藤康毅" />
            <meta property="book:author" content="陆宇杰" />
            <meta property="book:isbn" content="9787115567161" />
            </head><body><div id="info">
            <span class="pl">出版社:</span>
              <a href="https://book.douban.com/press/2609">人民邮电出版社</a>
            <br>
            <span class="pl">副标题:</span> 基于Python的理论与实现<br/>
            <span class="pl">出版年:</span> 2021-8<br/>
            </div></body></html>
            """
        let book = try #require(BookLookup.douban(html))
        #expect(book.title == "深度学习入门 & 实践")
        #expect(book.authors == ["斋藤康毅", "陆宇杰"])
        #expect(book.publisher == "人民邮电出版社")
        #expect(book.subtitle == "基于Python的理论与实现")
        #expect(book.year == "2021")
        // A page with no book on it (not found, or a check for robots).
        #expect(BookLookup.douban("<html><title>豆瓣</title></html>") == nil)
    }

    @Test func appleBooksAnswerGivesTheBook() throws {
        let json = #"{"resultCount": 1, "results": [{"trackName": "机器学习", "artistName": "周志华", "releaseDate": "2016-01-01T08:00:00Z"}]}"#
        let book = try #require(BookLookup.appleBooks(Data(json.utf8)))
        #expect(book.title == "机器学习")
        #expect(book.byline == "周志华 · 2016")
        #expect(BookLookup.appleBooks(Data(#"{"resultCount": 0, "results": []}"#.utf8)) == nil)
    }

    @Test func chineseBooksAreAskedOfDoubanFirst() {
        #expect(BookLookup.sources(for: "9787111571544").first == .douban)
        #expect(BookLookup.sources(for: "9780374275631").first == .openLibrary)
    }
}
