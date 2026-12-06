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
        "楽天市場", "rakuten", "yahoo!ショッピング", "yahoo!", "paypayモール", "paypayフリマ", "メルカリ", "mercari", "zozotown",
        "ヨドバシ", "ビックカメラ", "lohaco", "qoo10", "au pay マーケット", "ユニクロ", "uniqlo", "無印良品", "ニトリ",
    ]
    /// Words shops put after a name for search engines: Chinese shops' ("报价"), Japanese
    /// shops' ("通販", "公式通販").
    static let searchWords = ["行情", "报价", "价格", "评测", "怎么样", "多少钱", "参数", "图片", "通販", "オンラインストア"]

    public static func cleaned(_ name: String, store: String? = nil, host: String? = nil) -> String {
        var text = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let startedWithShop = text.firstMatch(of: #/(?i)^amazon\.[a-z.]+\s*:\s*/#) != nil
        text = text.replacing(#/(?i)^amazon\.[a-z.]+\s*:\s*/#, with: "")
        // Rakuten's "【楽天市場】Name：Shop": its shop's name after the last full-width colon.
        if let rakuten = text.firstMatch(of: #/^【楽天市場】\s*(.+?)\s*：[^：]{1,40}$/#) {
            text = String(rakuten.output.1)
        }
        // Mercari's "Name by メルカリ".
        text = text.replacing(#/\s+by\s+(?:メルカリ|Mercari)\s*$/#, with: "")
        // The shop's name before the product's, set apart by a bar or a dash ("Amazon.com |
        // Wool Coat"): only a shop's name alone, not a brand's that has it ("Amazon Basics").
        if let lead = text.firstMatch(of: #/^([^|\-–—_｜]{2,30}?)\s*[|\-–—_｜]\s*(.{4,})$/#),
           PageText.namesOnlyTheShop(String(lead.output.1)) {
            text = String(lead.output.2).trimmingCharacters(in: .whitespaces)
        }
        text = text.replacing(#/【[^】]*(?:行情|报价|价格|评测)[^】]*】/#, with: "")
        let own = Set([store, host.map(Self.siteName)].compactMap { $0?.lowercased() })
        // Trailing parts that name the shop or are search words, one at a time.
        for round in 0..<4 {
            guard let match = text.firstMatch(of: #/^(.+?)\s*([|:\-–—_｜：])\s*([^|:\-–—_｜：]{1,40})$/#) else { break }
            let tail = String(match.output.3).trimmingCharacters(in: .whitespaces).lowercased()
            let isShop = shopWords.contains { tail.contains($0) }
                || own.contains { $0.count >= 4 && tail.count >= 4 && (tail.contains($0) || $0.contains(tail)) }
            let isSearchWords = searchWords.contains { tail.contains($0) }
            // Amazon's category after its name (": Clothing, Shoes & Jewelry").
            let isCategory = startedWithShop && round == 0 && match.output.2 == ":"
            guard isShop || isSearchWords || isCategory else { break }
            text = String(match.output.1).trimmingCharacters(in: .whitespaces)
        }
        text = Self.withoutPromotion(text)
        text = Self.withoutShopCode(text)
        return text.isEmpty ? name : text
    }

    /// The name without the shop's own number for it at its end: Sephora's "Lip
    /// Sleeping Mask P420652", "… SKU: 6505727", "… Item #10294", a long run of digits.
    /// A model number stays: "WH-1000XM5", "A2337" and "V15" aren't a shop's codes.
    static func withoutShopCode(_ name: String) -> String {
        let codes: [Regex<Substring>] = [
            // A label, then a code with a digit in it: "Item Tracker" keeps its name.
            #/(?i)\s*[(\[]?\s*\b(?:sku|item\s*(?:no\.?|number|code|#)?|art\.?\s*-?nr\.?)\s*[:#]?\s*(?=[a-z0-9\-]{4,}\s*[)\]]?$)[a-z\-]*\d[a-z0-9\-]*\s*[)\]]?$/#,
            #/\s+[A-Z]\d{5,8}$/#,
            #/\s+#\d{4,}$/#,
            #/\s+\d{7,}$/#,
        ]
        var text = name
        for code in codes {
            guard let match = text.firstMatch(of: code) else { continue }
            let rest = text[..<match.range.lowerBound].trimmingCharacters(in: .whitespaces)
            // Something to call it is left: a word, not only a brand's initials.
            guard rest.contains(where: \.isLetter), rest.count >= 3 else { continue }
            text = rest
        }
        return text
    }

    /// A Chinese shop's name for its goods without the promotion around it: a bracketed
    /// one before it ("【国补叠加教育优惠/以旧换新】"), and the selling words after it
    /// ("设计办公 优惠直降 官方正品"). "【国补叠加教育优惠/以旧换新】 Apple/苹果 Mac mini 台式主机
    /// 2024款 M4 芯片 设计办公 优惠直降 官方正品" is "Apple/苹果 Mac mini 台式主机 2024款 M4 芯片".
    static func withoutPromotion(_ name: String) -> String {
        var text = name
        while let lead = text.firstMatch(of: #/^\s*【[^】]{1,40}】\s*/#), text[lead.range.upperBound...].count >= 4 {
            text.removeSubrange(lead.range)
        }
        // A Japanese shop's selling words after the name, bracketed: "【送料無料】", "【無料配達】",
        // "【ポイント10倍】", "【あす楽】", "【公式】".
        let japanese = #/\s*【(?:[^】]{0,12}(?:送料無料|無料配達|ポイント|倍|あす楽|公式|正規品|即納|クーポン|最大|OFF|セール|在庫あり|期間限定)[^】]{0,12})】\s*$/#
        while let tail = text.firstMatch(of: japanese), text[..<tail.range.lowerBound].count >= 4 {
            text.removeSubrange(tail.range)
        }
        let selling = #/^(?:优惠|直降|官方|正品|旗舰|包邮|顺丰|现货|速发|国补|国家补贴|以旧换新|教育优惠|新品|上市|爆款|限时|特价|秒杀|热卖|免息|分期|\d+期|授权|全国联保|联保|保障|叠加|促销|特惠|立减)+$/#
        let use = #/^(?:设计|办公|游戏|学习|家用|商用|编程|剪辑|学生|电竞)+$/#
        var words = text.split(separator: " ", omittingEmptySubsequences: true)
        while words.count > 2, let last = words.last, last.wholeMatch(of: selling) != nil || last.wholeMatch(of: use) != nil {
            words.removeLast()
        }
        return words.joined(separator: " ")
    }

    /// "www.walmart.com" → "walmart".
    static func siteName(_ host: String) -> String {
        let parts = host.lowercased().split(separator: ".")
        guard parts.count >= 2 else { return host }
        let generic: Set<Substring> = ["com", "co", "net", "org", "cn", "jp", "uk", "de", "fr", "hk"]
        return String(parts.dropLast().last { !generic.contains($0) } ?? parts[0])
    }
}
