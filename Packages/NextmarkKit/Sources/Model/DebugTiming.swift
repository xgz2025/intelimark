//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

#if DEBUG && canImport(os)
import Foundation
import os

/// Where a save's time goes, in development builds only (never in the App Store's):
/// one line a step in Xcode's console, "⏱ render www.walmart.com 6.4s price", to find
/// what keeps a shared product waiting. Only the site's name is written, never the
/// page's address or words.
public enum DebugTiming {
    static let logger = Logger(subsystem: "com.veloworkspaces.nextmark", category: "timing")

    public static func log(_ step: String, _ url: URL?, since start: ContinuousClock.Instant, _ detail: String = "") {
        let elapsed = ContinuousClock.now - start
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        let host = url?.host() ?? "-"
        let line = "⏱ \(step) \(host) \(String(format: "%.1f", seconds))s \(detail)"
        logger.notice("\(line, privacy: .public)")
    }

    /// A step that came this long after a moment on the clock: a save's ingest, after it
    /// was saved ("⏱ ingest www.bestbuy.com 160s after saving").
    public static func log(_ step: String, _ url: URL?, after date: Date, _ detail: String) {
        let host = url?.host() ?? "-"
        let line = "⏱ \(step) \(host) \(Int(Date().timeIntervalSince(date).rounded()))s \(detail)"
        logger.notice("\(line, privacy: .public)")
    }

    /// The text read from pictures of a PDF's pages (a ticket saved as images), and what
    /// it was read as: to find why a ticket isn't read. Unlike the other lines it has the
    /// page's words, so it's written only in development builds, as all of these are.
    public static func recognized(_ text: String, readAs: String) {
        logger.notice("⏱ picture text read as \(readAs, privacy: .public)\n\(text, privacy: .public)\n⏱ end of picture text")
    }

    /// Something that sets when the steps can run: the app coming to the front.
    public static func event(_ what: String) {
        logger.notice("⏱ \(what, privacy: .public)")
    }
}
#endif
