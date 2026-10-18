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

/// A product's name without its shop's: page titles say "Amazon.com: Wool Coat :
/// Clothing", "Wool Coat - Walmart.com", "Wool Coat | eBay", "大衣【行情 报价 价格 评测】-京东".
public enum ProductName {
    static let shopWords: Set<String> = [
        "amazon", "walmart", "ebay", "target", "best buy", "bestbuy", "etsy", "temu", "shein", "aliexpress", "ikea",
        "zalando", "asos", "costco", "macy's", "nordstrom", "wayfair", "home depot", "lowe's", "sephora",
        "京东", "淘宝", "天猫", "拼多多", "苏宁易购", "唯品会", "当当", "1688",
    ]
    /// Words Chinese shops put after a name for search engines.
    static let searchWords = ["行情", "报价", "价格", "评测", "怎么样", "多少钱", "参数", "图片"]

    public static func cleaned(_ name: String, store: String? = nil, host: String? = nil) -> String {
        var text = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let startedWithShop = text.firstMatch(of: #/(?i)^amazon\.[a-z.]+\s*:\s*/#) != nil
        text = text.replacing(#/(?i)^amazon\.[a-z.]+\s*:\s*/#, with: "")
        text = text.replacing(#/【[^】]*(?:行情|报价|价格|评测)[^】]*】/#, with: "")
        let own = Set([store, host.map(Self.siteName)].compactMap { $0?.lowercased() })
        // Trailing parts that name the shop or are search words, one at a time.
        for round in 0..<4 {
            guard let match = text.firstMatch(of: #/^(.+?)\s*([|:\-–—_｜])\s*([^|:\-–—_｜]{1,40})$/#) else { break }
            let tail = String(match.output.3).trimmingCharacters(in: .whitespaces).lowercased()
            let isShop = shopWords.contains { tail.contains($0) }
                || own.contains { $0.count >= 4 && tail.count >= 4 && (tail.contains($0) || $0.contains(tail)) }
            let isSearchWords = searchWords.contains { tail.contains($0) }
            // Amazon's category after its name (": Clothing, Shoes & Jewelry").
            let isCategory = startedWithShop && round == 0 && match.output.2 == ":"
            guard isShop || isSearchWords || isCategory else { break }
            text = String(match.output.1).trimmingCharacters(in: .whitespaces)
        }
        return text.isEmpty ? name : text
    }

    /// "www.walmart.com" → "walmart".
    static func siteName(_ host: String) -> String {
        let parts = host.lowercased().split(separator: ".")
        guard parts.count >= 2 else { return host }
        let generic: Set<Substring> = ["com", "co", "net", "org", "cn", "jp", "uk", "de", "fr", "hk"]
        return String(parts.dropLast().last { !generic.contains($0) } ?? parts[0])
    }
}
