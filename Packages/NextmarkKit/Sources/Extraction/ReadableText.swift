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
import Model

/// A small readability pass: drops chrome (navigation, scripts, footers), prefers
/// the largest `<article>`, then `<main>`, then `<body>`, and keeps paragraph breaks.
public enum ReadableText {
    public static let defaultMaxCharacters = 20_000

    static let comments = HTMLText.regex(#"<!--.*?-->"#)
    static let chrome = HTMLText.regex(
        #"<(script|style|noscript|svg|template|iframe|nav|header|footer|aside|form|button|select|figure)\b[^>]*>.*?</\1\s*>"#
    )
    static let article = HTMLText.regex(#"<article\b[^>]*>(.*?)</article\s*>"#)
    static let main = HTMLText.regex(#"<main\b[^>]*>(.*?)</main\s*>"#)
    static let body = HTMLText.regex(#"<body\b[^>]*>(.*?)(?:</body\s*>|$)"#)
    static let listItem = HTMLText.regex(#"<li\b[^>]*>"#)
    static let blockBreak = HTMLText.regex(
        #"<(?:br|hr)\b[^>]*>|</(?:p|div|li|h[1-6]|tr|section|blockquote|pre|dd|dt|table|ul|ol)\s*>|<(?:p|h[1-6]|tr|blockquote|pre)\b[^>]*>"#
    )
    static let anyTag = HTMLText.regex(#"<[^>]+>"#)

    /// The most of a reading copy's text kept for search: about a long article.
    public static let copyMaxCharacters = 30_000

    /// What a reading copy (`ReaderHTML`'s page) says, for search: its body whole,
    /// captions and lists included, without its title and byline (the item has them) or
    /// a formula's TeX source. Not the furniture rules a web page needs: the copy has none.
    public static func copyText(fromReaderHTML html: String, maxCharacters: Int = copyMaxCharacters) -> String? {
        var text = html
        if let start = html.range(of: "<div class=\"lw-body\">"),
           let end = html.range(of: "</article>", options: .backwards), start.upperBound <= end.lowerBound {
            text = String(html[start.upperBound..<end.lowerBound])
        } else if let bodyContent = HTMLText.matches(body, in: text).first?[1] {
            text = bodyContent
        }
        text = HTMLText.replacing(comments, in: text, with: " ")
        text = HTMLText.replacing(unread, in: text, with: " ")
        text = HTMLText.replacing(listItem, in: text, with: "\n")
        text = HTMLText.replacing(copyBreak, in: text, with: "\n")
        text = HTMLText.replacing(anyTag, in: text, with: " ")
        text = HTMLText.decodeEntities(text)
        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { HTMLText.collapseWhitespace(String($0)) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty else { return nil }
        return HTMLText.truncate(lines.joined(separator: "\n"), to: maxCharacters)
    }

    /// What a copy holds that isn't read: code that runs, style, drawings, a formula's source.
    static let unread = HTMLText.regex(
        #"<(script|style|noscript|template|svg|annotation|annotation-xml)\b[^>]*>.*?</\1\s*>"#
    )
    /// A copy's blocks, a figure's caption among them.
    static let copyBreak = HTMLText.regex(
        #"<(?:br|hr)\b[^>]*>|</(?:p|div|li|h[1-6]|tr|td|th|section|blockquote|pre|dd|dt|table|ul|ol|figure|figcaption)\s*>|<(?:p|h[1-6]|tr|blockquote|pre|figcaption)\b[^>]*>"#
    )

    public static func extract(fromHTML html: String, maxCharacters: Int = defaultMaxCharacters) -> String? {
        var text = HTMLText.replacing(comments, in: html, with: " ")
        text = HTMLText.replacing(chrome, in: text, with: " ")

        let articles = HTMLText.matches(article, in: text).compactMap { $0[1] }
        if let largest = articles.max(by: { $0.count < $1.count }) {
            text = largest
        } else if let mainContent = HTMLText.matches(main, in: text).first?[1] {
            text = mainContent
        } else if let bodyContent = HTMLText.matches(body, in: text).first?[1] {
            text = bodyContent
        }

        text = HTMLText.replacing(listItem, in: text, with: "\n• ")
        text = HTMLText.replacing(blockBreak, in: text, with: "\n")
        text = HTMLText.replacing(anyTag, in: text, with: " ")
        text = HTMLText.decodeEntities(text)

        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { HTMLText.collapseWhitespace(String($0)) }
            .filter { $0.count > 1 && !PageText.isFurniture($0) }
        guard !lines.isEmpty else { return nil }
        return HTMLText.truncate(lines.joined(separator: "\n"), to: maxCharacters)
    }
}
