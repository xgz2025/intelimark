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
import Model

/// The tab in front in Safari, by its link and title, as Laterwise's Safari extension last
/// saw it: noted by the extension itself (not by the page) whenever a tab comes in front,
/// changes its address or title, or finishes loading, so it's there before the page has
/// run anything, and for pages that run nothing (a PDF). Safari may share a page with no
/// link at all: its share script didn't run in time, on a big page or a tab just opened.
/// The share sheet then saves the tab in front. Only the latest, on this device only, never
/// in a private window, never synced.
public struct RecentTab: Codable, Sendable, Equatable {
    public var url: URL
    public var title: String?
    public var shownAt: Date

    public init(url: URL, title: String?, shownAt: Date = Date()) {
        self.url = url
        self.title = title
        self.shownAt = shownAt
    }

    public static var defaultURL: URL { AppGroup.containerURL.appending(path: "recent-tab.json") }

    /// A bound in case Safari said nothing since (it can quit the extension unseen): a page
    /// read for a long while, then shared.
    static let lifetime: TimeInterval = 3 * 60 * 60

    public func write(to file: URL = defaultURL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: file, options: .atomic)
    }

    /// The tab noted in front, if it's recent. Kept: it may be shared again.
    public static func take(from file: URL = defaultURL, now: Date = Date()) -> RecentTab? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let recent = try? decoder.decode(RecentTab.self, from: data),
              now.timeIntervalSince(recent.shownAt) < lifetime, now >= recent.shownAt.addingTimeInterval(-60)
        else { return nil }
        return recent
    }

    /// Forgotten: a tab whose address this extension may not keep is in front (a private
    /// window's, a browser page).
    public static func clear(at file: URL = defaultURL) {
        try? FileManager.default.removeItem(at: file)
    }

    /// Whether these shared words are only the tab's title (Safari may share a page as its
    /// title alone, with no link).
    func isTitle(_ words: String?) -> Bool {
        guard let words, let title else { return false }
        func letters(_ text: String) -> String { text.lowercased().filter { !$0.isWhitespace } }
        let shared = letters(words)
        return shared.count >= 2 && shared == letters(title)
    }
}

extension SharedContent {
    /// Safari shared the page with no link and nothing else of it, or its title alone: the
    /// tab in front, as Laterwise's Safari extension noted it. Not for words of the page
    /// (a selection), which `attachPage` and `usePage` place, and never for what another
    /// app shared.
    public mutating func useTab(_ recent: RecentTab?) {
        guard url == nil, files.isEmpty, selection == nil, safariGaveNoLink, let recent else { return }
        let nothing = (text?.isEmpty ?? true) && (title?.isEmpty ?? true)
        let titleAlone = ((text?.isEmpty ?? true) || recent.isTitle(text)) && ((title?.isEmpty ?? true) || recent.isTitle(title))
        guard nothing || titleAlone else { return }
        url = recent.url
        title = recent.title ?? title
        text = nil
        sourceApp = "com.apple.Safari"
    }
}
