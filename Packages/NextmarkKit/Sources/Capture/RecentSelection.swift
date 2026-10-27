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
public struct RecentSelection: Codable, Sendable, Equatable {
    public var url: URL
    public var title: String?
    public var quote: TextQuote
    public var selectedAt: Date

    public init(url: URL, title: String?, quote: TextQuote, selectedAt: Date = Date()) {
        self.url = url
        self.title = title
        self.quote = quote
        self.selectedAt = selectedAt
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
    /// recent; it's used once, then gone.
    public static func take(matching text: String, from file: URL = defaultURL, now: Date = Date()) -> RecentSelection? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let recent = try? decoder.decode(RecentSelection.self, from: data),
              now.timeIntervalSince(recent.selectedAt) < lifetime, now >= recent.selectedAt.addingTimeInterval(-60),
              recent.matches(text)
        else { return nil }
        try? FileManager.default.removeItem(at: file)
        return recent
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
