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

/// What a shop's link says about itself before it's opened.
public enum ShopLink {
    /// A Chinese marketplace's item (JD, Taobao and Tmall, Pinduoduo): its page's words
    /// around the product are the shop's (the person's nickname, "已买到的宝贝",
    /// "同款最低价"), not the product's, so none are shown for it; its shop is.
    public static func isChineseMarketplace(_ url: URL?) -> Bool {
        guard let host = url?.host()?.lowercased() else { return false }
        return ["jd.com", "jd.hk", "3.cn", "taobao.com", "tmall.com", "tb.cn", "yangkeduo.com", "pinduoduo.com"]
            .contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// A link to something only the shop's app shows: Pinduoduo's 多多买菜 (grocery)
    /// shares lead to a page urging its mini program ("前往多多买菜小程序"), not to the
    /// item; no web page shows these items, signed in or not. Read from a screenshot.
    public static func opensOnlyInApp(_ url: URL?) -> Bool {
        guard let url, let host = url.host()?.lowercased(),
              ["yangkeduo.com", "pinduoduo.com"].contains(where: { host == $0 || host.hasSuffix("." + $0) })
        else { return false }
        if url.path().hasSuffix("/ywgnpxpt.html") { return true }
        let page = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "_p_page" }?.value
        return page?.contains("downgrade_share_landing") == true
    }

    /// Pinduoduo: its pages say nothing of the product to a browser that isn't signed in,
    /// only its own name and logo; its shared links are all goods1.html, told apart by
    /// their share code.
    public static func sharesItsLogo(_ url: URL?) -> Bool {
        guard let host = url?.host()?.lowercased() else { return false }
        return ["yangkeduo.com", "pinduoduo.com"].contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// A shop whose prices and stock depend on where the person is: its store, ZIP or
    /// postcode, or delivery address (Walmart, Costco, Target, Best Buy, JD…). It shows
    /// them for the place set on its own page; Laterwise's shop page keeps that setting.
    public static func pricesByPlace(_ url: URL?) -> Bool {
        guard let host = url?.host()?.lowercased() else { return false }
        let shops = [
            "walmart.com", "walmart.ca", "costco.com", "costco.ca", "costco.com.au", "costco.co.uk", "target.com",
            "bestbuy.com", "bestbuy.ca", "homedepot.com", "homedepot.ca", "lowes.com", "kroger.com", "instacart.com",
            "samsclub.com", "wholefoodsmarket.com", "safeway.com", "woolworths.com.au", "coles.com.au", "tesco.com",
            "jd.com", "3.cn", "meituan.com", "hema.cn",
        ]
        return shops.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// Yen or yuan, by the shop: "¥" and "￥" are both, and a page or a price element
    /// often says nothing more. A Japanese shop's price (a .jp address, Apple's or
    /// Uniqlo's Japanese store, Mercari, Yodobashi…) is in yen; a Chinese shop's in yuan.
    /// Any other currency, or a shop of neither country, keeps the one read; a price read
    /// with none at a shop of either country is in its money.
    public static func currency(_ code: String?, at url: URL?) -> String? {
        guard code == nil || code == "CNY" || code == "JPY", let url else { return code }
        if isJapanese(url) { return "JPY" }
        if isChinese(url) { return "CNY" }
        // Amazon's short link in Asia (its Japanese app shares it): of its shops there, only
        // Japan's prices in "¥" (Singapore's and Australia's are in dollars).
        if code == "CNY", let host = url.host()?.lowercased(), host == "amzn.asia" || host.hasSuffix(".amzn.asia") { return "JPY" }
        return code
    }

    /// A shop that sells in Japan, in yen.
    public static func isJapanese(_ url: URL?) -> Bool {
        guard let url, let host = url.host()?.lowercased() else { return false }
        if host.hasSuffix(".jp") { return true }
        let shops = ["jp.mercari.com", "yodobashi.com", "biccamera.com", "zozo.jp", "rakuten.co.jp"]
        if shops.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return true }
        // A global shop's Japanese store: apple.com/jp/shop, uniqlo.com/jp/ja/….
        let global = ["apple.com", "uniqlo.com", "gu-global.com", "muji.com", "ikea.com", "nike.com", "adidas.com", "zara.com"]
        return global.contains(where: { host == $0 || host.hasSuffix("." + $0) }) && url.path().lowercased().hasPrefix("/jp")
    }

    /// An Amazon product's ASIN, from its page's address: "/Some-Name/dp/B0ABC12345/ref=…",
    /// "/gp/product/B0ABC12345", "/gp/aw/d/B0ABC12345" (the phone's).
    public static func amazonASIN(_ url: URL?) -> String? {
        guard let url, let host = url.host()?.lowercased(), host.contains("amazon.") else { return nil }
        return url.path().firstMatch(of: #/(?:/dp/|/gp/product/|/gp/aw/d/)([A-Z0-9]{10})(?![A-Z0-9])/#).map { String($0.output.1) }
    }

    /// An Amazon product's page with its own variant selected (`psc=1`): without it, the
    /// page of one of a product's variants may show the price range of all of them
    /// ("$24.00 – $36.00"), or the main variant's price. Nil for a page that has it
    /// already, or isn't an Amazon product's.
    public static func amazonVariantSelected(_ url: URL?) -> URL? {
        guard let url, amazonASIN(url) != nil, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        var items = parts.queryItems ?? []
        guard !items.contains(where: { $0.name == "psc" && $0.value == "1" }) else { return nil }
        items.removeAll { $0.name == "psc" || $0.name == "th" }
        items += [URLQueryItem(name: "th", value: "1"), URLQueryItem(name: "psc", value: "1")]
        parts.queryItems = items
        return parts.url
    }

    /// The canonical link names another variant of the product than the page's own, so
    /// the page's address, the one chosen, is the one to keep. Amazon names its main
    /// variant (Berry) as the page of every variant (Acai Mango).
    /// Shopify's `?variant=` and Sephora's `?skuId=` name the variant
    /// chosen, while the canonical link names only the product, the same for every variant.
    public static func namesAnotherVariant(canonical: URL?, page: URL?) -> Bool {
        if let chosen = amazonASIN(page), let named = amazonASIN(canonical) { return chosen != named }
        guard let page, let canonical, let chosen = variantID(in: page), variantID(in: canonical) != chosen,
              sameHost(page, canonical)
        else { return false }
        // The same product's page: "/products/topper", reached as itself or through a
        // collection ("/collections/lips/products/topper").
        let product = canonical.path().split(separator: "/").last
        return product != nil && page.path().split(separator: "/").last == product
    }

    /// `resolved` is the product's page at `current` with the variant chosen named: a
    /// Sephora app's link (one for every shade) given its shade's `?skuId=`.
    public static func addsVariant(to current: URL?, resolved: URL?) -> Bool {
        guard let current, let resolved, variantID(in: current) == nil, variantID(in: resolved) != nil, sameHost(current, resolved)
        else { return false }
        let product = current.path().split(separator: "/").last
        return product != nil && resolved.path().split(separator: "/").last == product
    }

    /// Query parameters a shop's link names its variant in: Shopify's `variant`, Sephora's,
    /// Best Buy's and Kohl's `skuId`, Target's `preselect` (the child item), eBay's `var`,
    /// Zara's `v1`, Ulta's `sku`, Wayfair's `piid`, Gap's `vid`, Uniqlo's colour and size
    /// codes, and the colour and size many shops name (Nordstrom's `color`, Lululemon's `sz`,
    /// Macy's `swatchColor`). `ProductURL.identifyingParameters` keeps them all.
    public static let variantParameters: Set<String> = [
        "variant", "variantid", "variant_id", "skuid", "sku_id", "sku", "preselect", "var", "v1", "piid", "vid",
        "colordisplaycode", "sizedisplaycode", "colorcode", "sizecode", "color", "colour", "size", "sz", "swatchcolor",
    ]

    /// The variant a shop's link names: "50569510748212" in "/products/topper?variant=50569510748212".
    public static func variantID(in url: URL?) -> String? {
        guard let url, let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        return items.first { variantParameters.contains($0.name.lowercased()) && !($0.value ?? "").isEmpty }?.value
    }

    private static func sameHost(_ a: URL, _ b: URL) -> Bool {
        func bare(_ url: URL) -> String? {
            guard let host = url.host()?.lowercased() else { return nil }
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }
        return bare(a) != nil && bare(a) == bare(b)
    }

    /// A shop that sells in mainland China, in yuan.
    public static func isChinese(_ url: URL?) -> Bool {
        guard let url, let host = url.host()?.lowercased() else { return false }
        if host.hasSuffix(".cn") || isChineseMarketplace(url) { return true }
        let shops = ["1688.com", "suning.com", "dangdang.com", "vip.com", "goofish.com", "dewu.com", "jd.hk"]
        if shops.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return true }
        let global = ["apple.com", "uniqlo.com", "muji.com", "ikea.com", "nike.com", "adidas.com", "zara.com"]
        return global.contains(where: { host == $0 || host.hasSuffix("." + $0) }) && url.path().lowercased().hasPrefix("/cn")
    }
}
