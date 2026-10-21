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
