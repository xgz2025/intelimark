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

/// The page last shown in Safari, with its link. Safari on iPad may share a page as its
/// words alone, with no link: its share script ran in another page, or not in time on
/// a big shop's (Taobao's, JD's). Laterwise's Safari extension notes the page on screen,
/// only the latest, on this device, for a while; the share sheet saves its link when
/// what Safari shared names that page. Never in a private window, never synced.
public struct RecentPage: Codable, Sendable, Equatable {
    public var url: URL
    public var title: String?
    /// The page's own description (its "og:description"), which Safari may share as its words.
    public var summary: String?
    public var shownAt: Date

    public init(url: URL, title: String?, summary: String?, shownAt: Date = Date()) {
        self.url = url
        self.title = title
        self.summary = summary
        self.shownAt = shownAt
    }

    public static var defaultURL: URL { AppGroup.containerURL.appending(path: "recent-page.json") }

    /// Long enough to look a product over and then share it.
    static let lifetime: TimeInterval = 60 * 60

    public func write(to file: URL = defaultURL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: file, options: .atomic)
    }

    /// The page just shown in Safari, if it's recent. Kept: the same page may be shared again.
    public static func take(from file: URL = defaultURL, now: Date = Date()) -> RecentPage? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let recent = try? decoder.decode(RecentPage.self, from: data),
              now.timeIntervalSince(recent.shownAt) < lifetime, now >= recent.shownAt.addingTimeInterval(-60)
        else { return nil }
        return recent
    }

    /// Whether these shared words are this page's: its title or description, whatever
    /// spaces are between them, in full or most of their stretches; a few words are
    /// too few to tell. Words alone, never nothing at all: a PDF Safari shares as nothing
    /// isn't the page before it.
    func names(_ words: [String]) -> Bool {
        let own = [title, summary].compactMap { $0 }.map(Self.letters).filter { $0.count >= Self.fewest }
        for shared in words.map(Self.letters) where shared.count >= Self.fewest {
            for page in own {
                if page.contains(shared) || shared.contains(page) { return true }
                let (shorter, longer) = shared.count < page.count ? (shared, page) : (page, shared)
                guard shorter.count >= 24 else { continue }
                let characters = Array(shorter)
                let pieces = stride(from: 0, to: characters.count - 11, by: 12).prefix(40).map { String(characters[$0..<($0 + 12)]) }
                if pieces.filter({ longer.contains($0) }).count * 10 >= pieces.count * 6 { return true }
            }
        }
        return false
    }

    /// Letters enough to name a page: "AirPods Pro" isn't one page, "AirPods Pro 2 主动降噪" is.
    static let fewest = 12

    private static func letters(_ text: String) -> String {
        text.lowercased().filter { !$0.isWhitespace }
    }
}

extension SharedContent {
    /// Words shared with no link that name the page just shown in Safari: that page, by
    /// its link (read again in the app for its description and price).
    public mutating func usePage(_ recent: RecentPage?) {
        guard url == nil, files.isEmpty, selection == nil, let recent,
              recent.names([text, title].compactMap { $0 })
        else { return }
        url = recent.url
        title = recent.title ?? title
        text = nil
        sourceApp = "com.apple.Safari"
    }
}
