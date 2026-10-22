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
}
