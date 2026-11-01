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

/// The links already saved, and when, for the share sheet to say "Already in
/// Laterwise" before a second save: it can't open the library, so the app keeps this
/// list in the App Group after each pass. Only on this device; never synced.
public enum SavedLinks {
    public static var defaultURL: URL { AppGroup.containerURL.appending(path: "saved-links.json") }

    /// A link as it names its page: without "www." or "m.", a trailing "/", its
    /// fragment, or the parameters sites add to track who shared it.
    public static func key(_ url: URL?) -> String? {
        guard let url, url.scheme == "https" || url.scheme == "http",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false), var host = components.host?.lowercased()
        else { return nil }
        for prefix in ["www.", "m.", "mobile."] where host.hasPrefix(prefix) { host.removeFirst(prefix.count) }
        let tracking: Set<String> = [
            "fbclid", "gclid", "igshid", "si", "spm", "ref", "ref_src", "share_source", "sb_share_source", "from", "feature", "_ga",
        ]
        let kept = (components.queryItems ?? [])
            .filter { item in
                let name = item.name.lowercased()
                return !tracking.contains(name) && !name.hasPrefix("utm_") && !name.hasPrefix("mc_")
            }
            .map { "\($0.name)=\($0.value ?? "")" }
            .sorted()
        let path = components.path.count > 1 && components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        return host + path + (kept.isEmpty ? "" : "?" + kept.joined(separator: "&"))
    }

    /// Writes the list: each link's key, and when it was saved.
    public static func write(_ saved: [String: Date], to url: URL = defaultURL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(saved).write(to: url, options: .atomic)
    }

    /// When this link was saved, if it was (as of the app's last pass).
    public static func savedAt(_ link: URL?, in url: URL = defaultURL) -> Date? {
        guard let key = key(link), let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return (try? decoder.decode([String: Date].self, from: data))?[key]
    }
}

/// How many highlights each saved page has, for the share sheet to say where a highlight
/// goes (Docs/highlights.md), and whether all of them are kept together (Pro): the app
/// keeps both in the App Group after each pass. Only on this device; never synced.
public enum SavedHighlights {
    public static var defaultURL: URL { AppGroup.containerURL.appending(path: "saved-highlights.json") }
    static let keepsAllKey = "highlights.keepsAll"
    /// How many Free keeps together on one page (`HighlightRecord.freeLimitPerPage`).
    public static let freeLimitPerPage = 3

    /// Each page's link key (`SavedLinks.key`), and how many highlights its item has.
    public static func write(_ counts: [String: Int], to url: URL = defaultURL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(counts).write(to: url, options: .atomic)
    }

    /// How many highlights this page has in Laterwise (as of the app's last pass).
    public static func count(for link: URL?, in url: URL = defaultURL) -> Int {
        guard let key = SavedLinks.key(link), let data = try? Data(contentsOf: url) else { return 0 }
        return (try? JSONDecoder().decode([String: Int].self, from: data))?[key] ?? 0
    }

    /// Whether any number are kept together on a page (Pro), as the app last knew.
    public static func keepsAll(defaults: UserDefaults? = UserDefaults(suiteName: AppGroup.identifier)) -> Bool {
        (defaults ?? .standard).bool(forKey: keepsAllKey)
    }

    public static func setKeepsAll(_ value: Bool, defaults: UserDefaults? = UserDefaults(suiteName: AppGroup.identifier)) {
        (defaults ?? .standard).set(value, forKey: keepsAllKey)
    }
}
