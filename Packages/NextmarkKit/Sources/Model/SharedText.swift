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

/// What shopping and social apps put around the link in the text they share or copy:
/// "【淘宝】假一赔四 https://e.tb.cn/h.… CA381 「Apple/苹果 MacBook…」",
/// "【京东】https://3.cn/… MF8335 「普利司通防爆轮胎 225/45R17」",
/// "Title… http://xhslink.com/a/… 复制本条信息，打开【小红书】App查看精彩内容！".
public enum SharedText {
    /// The first web link in the text. Links end at a space or a CJK character, which
    /// apps put straight after them.
    public static func firstLink(in text: String) -> URL? {
        guard let match = text.firstMatch(of: #/https?://[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+/#) else { return nil }
        var link = String(match.output)
        while let last = link.last, ".,;:!?)]'".contains(last) { link.removeLast() }
        guard let url = URL(string: link), url.host() != nil else { return nil }
        return url
    }

    /// The app that shared it, when the text says so: "【淘宝】…" → "淘宝".
    public static func app(in text: String) -> String? {
        guard let match = text.firstMatch(of: #/【(淘宝|天猫|京东|拼多多|闲鱼|唯品会|苏宁易购|小红书|抖音|快手|得物|当当)】/#) else {
            return nil
        }
        return String(match.output.1)
    }

    /// The item's name, when the text gives one plainly: in 「…」 (Taobao, Tmall, JD; the
    /// closing mark may be cut off), or the words of a share from an app known to put
    /// its own lines around them (小红书, 抖音, 哔哩哔哩). Nil for an ordinary sentence with a
    /// link, whose page has a better title.
    public static func title(in text: String) -> String? {
        if let quoted = text.firstMatch(of: #/「([^」\n]{2,})」?/#) {
            return cleaned(String(quoted.output.1))
        }
        // Bilibili: "【Title-哔哩哔哩】 https://b23.tv/…".
        if let bracket = text.firstMatch(of: #/【([^】]{4,})[-_](?:哔哩哔哩|bilibili)】/#) {
            return cleaned(String(bracket.output.1))
        }
        let markers = ["复制本条信息", "复制打开", "复制此链接", "打开【", "dou音", "抖音"]
        let isAppShare = app(in: text) != nil || markers.contains { text.contains($0) }
        guard isAppShare else { return nil }
        // The lines apps add around the link, share codes, and the link itself.
        let boilerplate: [Regex<Substring>] = [
            #/https?://\S+/#,
            #/复制本条信息[^\n]*/#,
            #/复制此链接[^\n]*/#,
            #/\d+(?:\.\d+)?\s*复制打开[^，,]*[，,]?\s*(?:看看)?/#,
            #/打开【[^】]*】(?:App)?[^\n]*/#,
            #/长按复制[^\n]*/#,
            #/点击链接[^\n]*/#,
            #/【[^】]{1,6}】/#,
            #/[￥$€][A-Za-z0-9]{6,}[￥$€]/#,
            #/(?:^|\s)[A-Z]{2}\d{3,4}(?=\s|$)/#,
            #/[?&]?tk=\S+/#,
            // Douyin's codes after its link ("T@Y.zG 07/01 ycN:/") and hashtags.
            #/\S*@\S*/#,
            #/(?:^|\s)\d{2}/\d{2}(?=\s|$)/#,
            #/\S+:/(?=\s|$)/#,
            #/#\S+/#,
        ]
        var rest = text
        for pattern in boilerplate {
            rest = rest.replacing(pattern, with: " ")
        }
        return cleaned(rest)
    }

    /// The product's name in what a shop's app shares with its link, with the variant
    /// chosen: "Check out this product at Sephora.com - LANEIGE Lip Sleeping Mask – … - Berry
    /// https://…" is "LANEIGE Lip Sleeping Mask – … - Berry". Nil for a text of no words.
    public static func productName(in text: String?) -> String? {
        guard let text else { return nil }
        let line = text.split(whereSeparator: \.isNewline)
            .map { $0.replacing(#/https?://\S+/#, with: " ").trimmingCharacters(in: .whitespaces) }
            .first { $0.count >= 3 }
        // The app's own words before the name: "Check out this product at Sephora.com - ".
        guard let named = line?.replacing(#/^(?i:check out|look at|found)\b[^-–—:]{0,60}?[-–—:]\s+/#, with: "") else {
            return nil
        }
        return cleaned(named)
    }

    /// A shared name's last part, the variant chosen, when a dash sets it off: "LANEIGE
    /// Lip Sleeping Mask – Intense Hydration - Strawberry Shortcake" is the product "LANEIGE
    /// Lip Sleeping Mask – Intense Hydration" in "Strawberry Shortcake".
    public static func variantPart(of name: String) -> (product: String, variant: String)? {
        let separator = [" - ", " – ", " — "].compactMap { name.range(of: $0, options: .backwards) }
            .max { $0.lowerBound < $1.lowerBound }
        guard let separator else { return nil }
        let product = name[..<separator.lowerBound].trimmingCharacters(in: .whitespaces)
        let variant = name[separator.upperBound...].trimmingCharacters(in: .whitespaces)
        guard product.count >= 3, !variant.isEmpty, variant.count <= 60 else { return nil }
        // A price or a discount ("Wool Coat - $79.99", "- 20% off") is no variant: the same
        // coat shared again after a price drop is the coat saved.
        guard variant.firstMatch(of: #/[$€£¥￥₩₹%]|\d[.,]\d{2}(?!\d)/#) == nil else { return nil }
        return (product, variant)
    }

    static func cleaned(_ text: String) -> String? {
        let collapsed = text
            .replacing(#/\s+/#, with: " ")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "，,。.:：-–—|「」")))
        return collapsed.count >= 2 ? String(collapsed.prefix(140)) : nil
    }
}
