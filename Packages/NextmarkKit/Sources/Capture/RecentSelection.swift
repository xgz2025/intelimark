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

/// The text last selected on a page in Safari, with the page it's on. Safari on iPhone
/// and iPad shares a selection ("Share…" in its menu) as the words alone, with no link:
/// Laterwise's Safari extension notes the page as the text is selected, and the share
/// sheet puts the two together, so the words are saved as a highlight that opens at
/// its place. Only the latest is kept, on this device, for a short while; never synced.
/// It stays while it lasts, whatever is done with it: the share sheet may be cancelled
/// and the words shared again.
public struct RecentSelection: Codable, Sendable, Equatable {
    public var url: URL
    public var title: String?
    public var quote: TextQuote
    public var selectedAt: Date
    /// When the words stopped being selected (the page's text deselected, or the page
    /// loaded again). The words shared alone still find them; the page shared isn't
    /// given them any more.
    public var clearedAt: Date?

    public init(url: URL, title: String?, quote: TextQuote, selectedAt: Date = Date(), clearedAt: Date? = nil) {
        self.url = url
        self.title = title
        self.quote = quote
        self.selectedAt = selectedAt
        self.clearedAt = clearedAt
    }

    public static var defaultURL: URL { AppGroup.containerURL.appending(path: "recent-selection.json") }

    /// Long enough to choose Share and Laterwise, not so long it outlives the page.
    static let lifetime: TimeInterval = 30 * 60

    public func write(to file: URL = defaultURL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: file, options: .atomic)
    }

    /// The selection these shared words came from, if it was the last one made and it's
    /// recent. Kept: the share sheet may be cancelled, and the same words shared again.
    /// Not when a page on another site was shown after it (`pageFile`, `RecentPage`): the
    /// person has moved on, and words like these are that page's, never the one before.
    public static func find(
        matching text: String, from file: URL = defaultURL, pageFile: URL = RecentPage.defaultURL, now: Date = Date()
    ) -> RecentSelection? {
        guard let recent = read(file, now: now), recent.matches(text) else { return nil }
        if let shown = RecentPage.take(from: pageFile, now: now), shown.shownAt > recent.selectedAt,
           !sameSite(shown.url, recent.url) {
            return nil
        }
        return recent
    }

    /// The same site, whatever page of it: a page that changes its address as it's read
    /// (a feed's, a shop's) is still where the words were selected.
    static func sameSite(_ a: URL, _ b: URL) -> Bool {
        func site(_ url: URL) -> String? {
            guard var host = url.host()?.lowercased() else { return nil }
            for prefix in ["www.", "m.", "mobile."] where host.hasPrefix(prefix) { host.removeFirst(prefix.count) }
            return host
        }
        return site(a) != nil && site(a) == site(b)
    }

    /// The words selected on this page and still selected, for the page shared with no
    /// words (Safari's Share button on the Mac, which shares the link alone): it's saved
    /// as a highlight there, as the Laterwise button saves it. Kept: still selected, they
    /// may be shared again.
    public static func selected(onPage page: URL, from file: URL = defaultURL, now: Date = Date()) -> RecentSelection? {
        guard let recent = read(file, now: now), recent.clearedAt == nil, samePage(recent.url, page) else { return nil }
        return recent
    }

    /// The words on this page are no longer selected (or the page loaded again).
    public static func clear(onPage page: URL, from file: URL = defaultURL, now: Date = Date()) {
        guard var recent = read(file, now: now), recent.clearedAt == nil, samePage(recent.url, page) else { return }
        recent.clearedAt = now
        try? recent.write(to: file)
    }

    private static func read(_ file: URL, now: Date) -> RecentSelection? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let recent = try? decoder.decode(RecentSelection.self, from: data),
              now.timeIntervalSince(recent.selectedAt) < lifetime, now >= recent.selectedAt.addingTimeInterval(-60)
        else { return nil }
        return recent
    }

    /// The same page, whatever its fragment (a highlight's "#:~:text=…").
    static func samePage(_ a: URL, _ b: URL) -> Bool {
        func key(_ url: URL) -> String? {
            guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
            parts.fragment = nil
            parts.host = parts.host?.lowercased()
            return parts.string
        }
        return key(a) != nil && key(a) == key(b)
    }

    /// The same words, whatever spaces and line breaks each side put between them. A long
    /// selection is cut when it's noted: the shared words start with what was kept. Across
    /// a page's lists and headings, Safari's words and the page's can differ a little
    /// between (a bullet, a "[edit]"): most of its stretches the same is enough.
    func matches(_ text: String) -> Bool {
        let shared = Self.letters(text)
        let selected = Self.letters(quote.exact)
        guard !selected.isEmpty else { return false }
        if shared == selected { return true }
        let (shorter, longer) = shared.count < selected.count ? (shared, selected) : (selected, shared)
        if longer.hasPrefix(shorter), shorter.count * 5 >= longer.count * 4 || shorter.count >= 1000 { return true }
        guard shorter.count >= 24, shorter.count * 2 >= longer.count || shorter.count >= 1000 else { return false }
        let characters = Array(shorter)
        let pieces = stride(from: 0, to: characters.count - 11, by: 12).prefix(80).map { String(characters[$0..<($0 + 12)]) }
        let found = pieces.filter { longer.contains($0) }.count
        return found * 10 >= pieces.count * 6
    }

    private static func letters(_ text: String) -> String {
        text.filter { !$0.isWhitespace }
    }
}

extension SharedContent {
    /// A page shared with no words (Safari's Share button on the Mac), whose words are
    /// still selected there: a highlight on it.
    public mutating func attachSelection(_ recent: RecentSelection?) {
        guard let url, selection == nil, text == nil, let recent, RecentSelection.samePage(url, recent.url) else { return }
        selection = recent.quote
        title = title ?? recent.title
        sourceApp = sourceApp ?? "com.apple.Safari"
    }

    /// Words shared with no link, that were just selected on a page in Safari: a
    /// highlight on that page.
    public mutating func attachPage(from recent: RecentSelection?) {
        guard url == nil, let recent else { return }
        url = recent.url
        title = recent.title ?? title
        selection = recent.quote
        text = nil
        sourceApp = "com.apple.Safari"
    }
}
