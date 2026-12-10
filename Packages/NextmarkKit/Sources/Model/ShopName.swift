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

/// A shop's name as people say it ("Sephora", "Amazon", "Walmart"), not its address
/// ("sephora.com") or its company's ("Amazon.com Services LLC"): what tells one row of
/// a comparison from the next.
public enum ShopName {
    /// Known shops, by a part of their address. The marketplace, not the seller on it:
    /// a product sold on Amazon by another company is still compared as Amazon's.
    static let known: [(domain: String, name: String)] = [
        ("amazon", "Amazon"), ("walmart", "Walmart"), ("sephora", "Sephora"), ("target", "Target"),
        ("bestbuy", "Best Buy"), ("ebay", "eBay"), ("etsy", "Etsy"), ("costco", "Costco"), ("ulta", "Ulta Beauty"),
        ("macys", "Macy's"), ("nordstrom", "Nordstrom"), ("homedepot", "The Home Depot"), ("lowes", "Lowe's"),
        ("wayfair", "Wayfair"), ("ikea", "IKEA"), ("apple", "Apple"), ("temu", "Temu"), ("shein", "SHEIN"),
        ("aliexpress", "AliExpress"), ("zalando", "Zalando"), ("asos", "ASOS"), ("newegg", "Newegg"),
        ("bhphotovideo", "B&H"), ("kohls", "Kohl's"), ("cvs", "CVS"), ("walgreens", "Walgreens"),
        ("jd", "京东"), ("taobao", "淘宝"), ("tmall", "天猫"), ("yangkeduo", "拼多多"), ("pinduoduo", "拼多多"),
        ("suning", "苏宁易购"), ("vip", "唯品会"), ("dangdang", "当当"), ("1688", "1688"),
        ("rakuten", "楽天市場"), ("yodobashi", "ヨドバシ"), ("biccamera", "ビックカメラ"), ("zozo", "ZOZOTOWN"),
        ("mercari", "メルカリ"), ("uniqlo", "UNIQLO"), ("muji", "無印良品"), ("nitori-net", "ニトリ"), ("lohaco", "LOHACO"),
        ("qoo10", "Qoo10"),
    ]

    /// The shop's name: a known shop's by its address; else the name the page gave its
    /// shop or its site, without ".com"; else its address's own name ("walmart" is
    /// "Walmart"). Nil when nothing says.
    public static func readable(store: String?, siteName: String?, host: String?) -> String? {
        if let host = host?.lowercased() {
            let labels = host.split(separator: ".").map(String.init)
            // Yahoo! Japan's shop, not Yahoo's news.
            if host.hasPrefix("shopping.yahoo.") { return "Yahoo!ショッピング" }
            for (domain, name) in known where labels.dropLast().contains(domain) {
                return name
            }
        }
        for candidate in [store, siteName] {
            guard let candidate = candidate.map(withoutDomainEnding)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !candidate.isEmpty, candidate.count <= 30
            else { continue }
            return candidate
        }
        guard let host, !host.isEmpty else { return nil }
        let name = ProductName.siteName(host)
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// "Walmart.com" is "Walmart", "Amazon.co.jp" is "Amazon".
    static func withoutDomainEnding(_ name: String) -> String {
        name.replacing(#/(?i)\.(?:com|net|org|co|jp|cn|uk|de|fr|ca|com\.au|co\.uk|co\.jp|com\.cn)(?:\.[a-z]{2})?$/#, with: "")
    }
}
