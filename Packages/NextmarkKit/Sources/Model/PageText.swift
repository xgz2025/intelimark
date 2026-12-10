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

/// The words a page has for getting around it, not about what it is: skip links,
/// sign-in prompts, menus ("Skip to main content", "Hi! Sign in or register"). Left out
/// of summaries and snippets, which would otherwise start with them.
public enum PageText {
    /// Lines that are only page furniture, compared lowercased without punctuation.
    static let furniture: Set<String> = [
        "skip to", "skip to main content", "skip to content", "skip to footer", "skip to navigation",
        "skip to main navigation", "skip to search", "skip to product information", "main content", "content",
        "hi sign in or register", "sign in or register", "sign in", "sign up", "register", "log in", "login",
        "menu", "cart", "account", "my account", "search", "close", "back to top", "home", "help",
        "accessibility", "accessibility help", "keyboard shortcuts", "shop by category", "all categories",
        "跳到主要内容", "登录", "注册", "购物车", "搜索", "首页", "菜单",
        // JD's and Taobao's page headers.
        "京东首页", "手机京东", "我的京东", "京东会员", "企业采购", "商家服务", "网站导航", "你好请登录", "免费注册",
        "网页无障碍", "无障碍", "淘宝网首页", "天猫首页", "手机逛淘宝", "我的淘宝", "亲请登录", "千牛卖家中心", "联系客服",
        "已买到的宝贝", "我的订单", "同款最低价",
    ]

    /// `text` without lines of page furniture, and without the skip links run together at
    /// its start ("skip to main contentskip to footer").
    public static func withoutFurniture(_ text: String) -> String {
        let lines = text.split(whereSeparator: \.isNewline).compactMap { line -> String? in
            var line = line.trimmingCharacters(in: .whitespaces)
            while let skip = line.firstMatch(of: #/(?i)^(?:skip to (?:main |the )?(?:content|footer|navigation|search))\s*/#) {
                line.removeSubrange(skip.range)
            }
            return line.isEmpty || isFurniture(line) ? nil : line
        }
        return lines.joined(separator: "\n")
    }

    /// A description without the HTML a page left in it: Sephora's "<p>Shop LANEIGE's
    /// …</p>", or the same escaped ("&lt;p&gt;…"). A tag starts with a letter or a slash,
    /// so "size < 5" keeps its words; a paragraph or a line break ends a line.
    public static func withoutTags(_ text: String) -> String {
        guard text.contains("<") || text.contains("&lt;") else { return text }
        var result = text
        if !result.contains("<") {
            result = result.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
        }
        result = result.replacing(#/(?i)<\s*(?:br|/p|/div|/li|/h[1-6])\b[^<>]*>/#, with: "\n")
        result = result.replacing(#/</?[A-Za-z][A-Za-z0-9\-]*(?:\s[^<>]*)?/?>/#, with: "")
        for (entity, character) in [
            ("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&amp;", "&"),
        ] {
            result = result.replacingOccurrences(of: entity, with: character)
        }
        return result.split(whereSeparator: \.isNewline)
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// A page that stands in front of the one saved: a sign-in, a robot check, an
    /// error. Its title and text aren't the item's.
    public static func isGate(title: String?) -> Bool {
        guard let title = title?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !title.isEmpty else { return false }
        let gates = [
            "登录", "欢迎登录", "安全验证", "验证码", "滑块验证", "访问被拒绝", "sign in", "log in", "login", "robot check",
            "access denied", "just a moment", "attention required", "are you a robot", "verify you are human",
            "captcha", "page not found", "404",
        ]
        guard title.count <= 40 else { return false }
        // The gate is the title, or one part of it ("Sign in | Amazon", "安全验证 - 拼多多").
        let parts = title.split(whereSeparator: { "|-–—·:：_".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }
        return gates.contains { gate in title == gate || parts.contains(gate) || parts.contains { $0.hasPrefix(gate + "…") || $0.hasPrefix(gate + "...") } }
    }

    /// A shop's sign-in page, by its address: Pinduoduo's `login.html`, Taobao's
    /// `login.m.taobao.com`, JD's `plogin.m.jd.com`.
    public static func isSignInPage(_ url: URL?) -> Bool {
        guard let url, let host = url.host()?.lowercased() else { return false }
        // A part of the path that's the sign-in itself, not a product named "Login …".
        let parts = url.pathComponents.map { ($0.lowercased() as NSString).deletingPathExtension }
        return host.hasPrefix("login.") || host.hasPrefix("plogin.") || host.hasPrefix("passport.")
            || parts.contains { ["login", "signin", "sign-in", "sign_in", "logon"].contains($0) }
    }

    /// A picture's address as the app can load it: "//cdn.example.com/a.jpg" (the page's
    /// own scheme, Shein's) and "http://…" (Shopify shops' `og:image`) become https. The
    /// system loads no plain-http picture in the app, and shops' picture servers serve
    /// each over https too.
    public static func secureImage(_ address: String) -> String {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("//") { return "https:" + trimmed }
        if trimmed.lowercased().hasPrefix("http://") { return "https://" + trimmed.dropFirst("http://".count) }
        return trimmed
    }

    /// `secureImage(_:)` for a URL; nil for an address that's no web picture's.
    public static func secureImage(_ url: URL?) -> URL? {
        guard let url else { return nil }
        if url.isFileURL { return url }
        return URL(string: secureImage(url.absoluteString))
    }

    /// A picture that's a site's logo or icon, not what the page is about.
    public static func isLogoImage(_ address: String?) -> Bool {
        guard let url = address.flatMap({ URL(string: $0) }) else { return false }
        let path = url.path().lowercased()
        // Amazon's own pictures (Prime's badge, a deal's): its products' are under /images/I/.
        if let host = url.host()?.lowercased(), host.hasSuffix("media-amazon.com") || host.hasSuffix("ssl-images-amazon.com"),
           path.contains("/images/g/") {
            return true
        }
        return ["logo", "favicon", "touch-icon", "apple-icon", "/icon"].contains { path.contains($0) }
    }

    /// A page the site's bot protection put in place of the one asked for (Akamai's
    /// "Access Denied" at Next and Best Buy, Cloudflare's "Attention Required"): no
    /// answer there gets past it, unlike a sign-in or a "Just a moment" check.
    public static func isBlockPage(title: String?) -> Bool {
        guard let title = title?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !title.isEmpty else { return false }
        return ["access denied", "访问被拒绝", "attention required", "403 forbidden", "forbidden", "request blocked", "request rejected"]
            .contains { title == $0 || title.hasPrefix($0 + " ") || title.hasPrefix($0 + " |") || title.hasPrefix($0 + "!") }
    }

    /// A shop page title that names only the shop, or says "product page": what its
    /// page says to a browser that isn't signed in (Pinduoduo, Taobao), or what a
    /// signed-in Pinduoduo page is titled. Its description is then the shop's, and as a
    /// name it's no product's.
    public static func namesOnlyTheShop(_ title: String?) -> Bool {
        guard let title = title?.lowercased(), !title.isEmpty else { return false }
        let generic: Set<String> = [
            "拼多多", "拼多多商城", "淘宝", "淘宝网", "手机淘宝", "手机淘宝网", "天猫", "天猫tmall", "天猫tmallcom", "tmall",
            "天猫商城", "京东", "京东商城", "京东jd", "jd", "jdcom", "京东jdcom", "商品详情", "商品详情页", "宝贝详情",
            "pinduoduo", "taobao", "taobaocom", "temu", "shein",
            // Amazon's phone pages are titled "Amazon.com" alone; other shops' names, as a
            // page that isn't the product's has them.
            "amazon", "amazoncom", "amazoncouk", "amazonca", "amazoncomau", "amazonde", "amazonfr", "amazones",
            "amazonit", "amazoncojp", "amazonin", "amazoncn", "walmart", "walmartcom", "bestbuy", "bestbuycom",
            "target", "targetcom", "etsy", "etsycom", "ebay", "ebaycom", "costco", "costcocom", "aliexpress",
            "aliexpresscom", "temucom", "sheincom",
            // Japan's shops, as their pages that aren't a product's are titled.
            "楽天市場", "楽天", "rakuten", "rakutenichiba", "yahooショッピング", "yahoo", "paypayモール", "paypayフリマ",
            "メルカリ", "mercari", "zozotown", "zozo", "ヨドバシcom", "ヨドバシ", "ビックカメラcom", "ビックカメラ",
            "lohaco", "qoo10", "aupayマーケット", "ユニクロ", "uniqlo", "無印良品", "muji", "ニトリ", "ニトリネット",
            "通販", "公式通販", "オンラインストア", "公式オンラインストア",
            // Its slogan, as JD's home page has it: "京东(JD.COM)-正品低价、品质保障、配送及时、轻松购物！".
            "正品低价品质保障配送及时轻松购物", "多快好省", "理想生活上天猫",
        ]
        let parts = title.split(whereSeparator: { "|-–—·:：_".contains($0) })
            .map { $0.filter { $0.isLetter || $0.isNumber } }
            .filter { !$0.isEmpty }
        return !parts.isEmpty && parts.allSatisfy(generic.contains)
    }

    /// Text that's a price or a payment plan, not a name: "￥10.80 x 3期" (JD's
    /// instalments), "¥ 299".
    public static func isPriceLike(_ text: String?) -> Bool {
        guard let text, !text.isEmpty else { return false }
        return text.firstMatch(of: #/[¥￥$€£]\s*\d|[x×*]\s*\d+\s*期|^[^\p{L}]*$/#) != nil
    }

    /// A page tab's label with its count, not a name: "用户评价·600+" (Tmall's reviews).
    public static func isTabLabel(_ text: String?) -> Bool {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return false }
        return text.firstMatch(of: #/[·•]\s*\d+\+?$|^(?:用户)?(?:评价|评论|问大家)/#) != nil
    }

    /// A shop's description of itself, not of a product: what its home page says, where
    /// it sends a browser that isn't signed in ("京东JD.COM-专业的综合网上购物商城…").
    public static func isShopBlurb(_ text: String?) -> Bool {
        guard let text, !text.isEmpty else { return false }
        return text.firstMatch(of: #/综合网上购物商城|正品低价、品质保障|拼多多是国内|亚洲较大的网上交易平台|理想生活上天猫/#) != nil
    }

    public static func isFurniture(_ line: String) -> Bool {
        let key = line.lowercased()
            .unicodeScalars.filter { !CharacterSet.punctuationCharacters.contains($0) && !CharacterSet.symbols.contains($0) }
            .map(String.init).joined()
            .split(separator: " ").joined(separator: " ")
        return key.count <= 1 || furniture.contains(key)
    }
}
