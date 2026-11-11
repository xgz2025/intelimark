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
