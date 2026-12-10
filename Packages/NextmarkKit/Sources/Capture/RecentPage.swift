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
    /// The product's name as the page shows it, where its title names only the shop
    /// (Taobao's "商品详情").
    public var name: String?
    /// What the page showed that only its page could tell: its headline, and a product's
    /// shown name, variant, picture and price (the `laterwise:` tags of `PageCapture`).
    /// For a share that comes without Safari's page script results, which is how Safari
    /// shares a busy page, one still loading or running its own scripts.
    public var details: [String: String]?
    public var shownAt: Date

    public init(
        url: URL, title: String?, summary: String?, name: String? = nil, details: [String: String]? = nil,
        shownAt: Date = Date()
    ) {
        self.url = url
        self.title = title
        self.summary = summary
        self.name = name
        self.details = details.flatMap(Self.kept)
        self.shownAt = shownAt
    }

    /// The details kept: these tags alone, each short; none at all is nil.
    static func kept(_ details: [String: String]) -> [String: String]? {
        var kept: [String: String] = [:]
        for (key, value) in details {
            guard let longest = detailKeys[key] else { continue }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { kept[key] = String(trimmed.prefix(longest)) }
        }
        return kept.isEmpty ? nil : kept
    }

    /// Each detail kept, by its tag, and its longest.
    static let detailKeys: [String: Int] = [
        "laterwise:headline": 300, "laterwise:name": 300, "laterwise:variant": 120, "laterwise:image": 1000,
        "laterwise:price": 40, "laterwise:currency": 10, "laterwise:priceSource": 20,
    ]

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

    /// Whether these shared words are this page's: its title, description or product
    /// name, whatever spaces are between them, in full or most of their stretches; a few
    /// words are too few to tell, unless they're the whole title of the page shown a
    /// moment ago (a shop's "商品详情"). Words alone, never nothing at all: a PDF Safari
    /// shares as nothing isn't the page before it.
    func names(_ words: [String], now: Date = Date()) -> Bool {
        let sharedWords = words.map(Self.letters)
        if let shownTitle = title.map(Self.letters), shownTitle.count >= 2, sharedWords.contains(shownTitle),
           now.timeIntervalSince(shownAt) < Self.sameTitleWithin {
            return true
        }
        let own = [title, summary, name].compactMap { $0 }.map(Self.letters).filter { $0.count >= Self.fewest }
        for shared in sharedWords where shared.count >= Self.fewest {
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
    /// A page's whole title, however short, names it this soon after it was shown.
    static let sameTitleWithin: TimeInterval = 10 * 60

    private static func letters(_ text: String) -> String {
        text.lowercased().filter { !$0.isWhitespace }
    }
}

extension SharedContent {
    /// Words shared with no link that name the page just shown in Safari: that page, by
    /// its link (read again in the app for its description and price), named by its
    /// product where its title names only the shop.
    public mutating func usePage(_ recent: RecentPage?, now: Date = Date()) {
        guard url == nil, files.isEmpty, selection == nil, let recent,
              recent.names([text, title].compactMap { $0 }, now: now)
        else { return }
        url = recent.url
        let shopOnly = recent.title == nil || PageText.namesOnlyTheShop(recent.title)
        title = (shopOnly ? recent.name : nil) ?? recent.title ?? title
        text = nil
        sourceApp = "com.apple.Safari"
    }

    /// A page Safari shared without its page script's results, found by the Safari
    /// extension's notes: what the page showed, as the extension noted it, when it noted
    /// this very page (its whole address: a product's variant is in it). Its headline for
    /// its title where the page titles itself for search engines; a product's shown name,
    /// variant, picture and price.
    public mutating func useShownDetails(_ recent: RecentPage?) {
        guard safariGaveNoLink, page == nil, let url, let recent, let details = recent.details,
              RecentSelection.samePage(url, recent.url)
        else { return }
        title = PageHeadline.title(pageTitle: title, meta: details) ?? title
        if let shown = details["laterwise:name"], title == nil || PageText.namesOnlyTheShop(title) {
            title = shown
        }
        page = PageContext(meta: details)
    }
}
