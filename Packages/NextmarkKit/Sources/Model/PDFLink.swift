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

/// A link to a PDF, by its look: a ".pdf" path, or a paper archive's PDF.
public enum PDFLink {
    public static func isPDF(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https" || url.scheme == "http", let host = url.host()?.lowercased() else { return false }
        let path = url.path().lowercased()
        return path.hasSuffix(".pdf")
            || (["arxiv.org", "www.arxiv.org", "export.arxiv.org"].contains(host) && path.hasPrefix("/pdf/"))
            || (host == "openreview.net" && path == "/pdf")
    }
}
