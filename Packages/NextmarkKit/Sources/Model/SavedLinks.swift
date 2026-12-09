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
    /// The colours a highlight can have (`HighlightColor`); the first is the default.
    public static let colors = ["yellow", "green", "blue", "pink", "purple"]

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

    /// Whether Safari shows the bar of colours under selected text (Pro; a setting, on by
    /// default). Highlights saved are drawn on their pages either way.
    public static let colorBarKey = "highlights.colorBar"

    public static func showsColorBar(defaults: UserDefaults? = UserDefaults(suiteName: AppGroup.identifier)) -> Bool {
        (defaults ?? .standard).object(forKey: colorBarKey) as? Bool ?? true
    }
}

/// A saved highlight as Laterwise's Safari extension draws it on its page (Pro): its
/// words with their context, and its colour.
public struct PageHighlight: Codable, Sendable, Equatable {
    public var id: String
    public var exact: String
    public var prefix: String?
    public var suffix: String?
    /// Nil for the default (yellow).
    public var color: String?

    public init(id: String, exact: String, prefix: String? = nil, suffix: String? = nil, color: String? = nil) {
        self.id = id
        self.exact = exact
        self.prefix = prefix
        self.suffix = suffix
        self.color = color
    }

    public var dictionary: [String: Any] {
        var values: [String: Any] = ["id": id, "exact": exact, "color": color ?? SavedHighlights.colors[0]]
        if let prefix { values["prefix"] = prefix }
        if let suffix { values["suffix"] = suffix }
        return values
    }
}

/// The saved highlights of each page, for the Safari extension to draw them when the page
/// is open again (Pro; Docs/highlights.md): the app keeps a file for each site in the
/// App Group, by the pages' link keys, and none without Pro. Only on this device.
public enum HighlightIndex {
    public static var defaultDirectory: URL { AppGroup.containerURL.appending(path: "Highlights", directoryHint: .isDirectory) }

    /// A site's file: its host as link keys name it ("example.com").
    static func file(forHost host: String, in directory: URL) -> URL {
        directory.appending(path: host + ".json")
    }

    static func host(ofKey key: String) -> String? {
        key.split(separator: "/", maxSplits: 1).first.map(String.init)
    }

    /// Every page's highlights, by link key: one file per site, sites without any removed.
    public static func write(_ pages: [String: [PageHighlight]], to directory: URL = defaultDirectory) throws {
        var sites: [String: [String: [PageHighlight]]] = [:]
        for (key, highlights) in pages where !highlights.isEmpty {
            guard let host = host(ofKey: key), host.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == ":" })
            else { continue }
            sites[host, default: [:]][key] = highlights
        }
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        for (host, pages) in sites {
            let data = try encoder.encode(pages)
            let file = file(forHost: host, in: directory)
            // Unchanged sites aren't written again.
            if (try? Data(contentsOf: file)) != data { try data.write(to: file, options: .atomic) }
        }
        let kept = Set(sites.keys.map { $0 + ".json" })
        for name in (try? manager.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? [] where !kept.contains(name) {
            try? manager.removeItem(at: directory.appending(path: name))
        }
    }

    /// A highlight just made on a page in Safari, kept for drawing it again before
    /// Laterwise next opens (the app then writes every page's from its library, this one's
    /// with its own ID). The same words already there take its colour instead.
    public static func add(_ highlight: PageHighlight, for page: URL, in directory: URL = defaultDirectory) throws {
        guard let key = SavedLinks.key(page), let host = host(ofKey: key),
              host.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == ":" })
        else { return }
        let file = file(forHost: host, in: directory)
        var pages = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: [PageHighlight]].self, from: $0) } ?? [:]
        func letters(_ text: String) -> String { text.filter { !$0.isWhitespace }.lowercased() }
        var highlights = pages[key] ?? []
        if let same = highlights.firstIndex(where: { letters($0.exact) == letters(highlight.exact) }) {
            highlights[same].color = highlight.color
        } else {
            highlights.append(highlight)
        }
        pages[key] = highlights
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try encoder.encode(pages).write(to: file, options: .atomic)
    }

    /// No highlights drawn (Pro has ended): the files go.
    public static func clear(_ directory: URL = defaultDirectory) {
        try? FileManager.default.removeItem(at: directory)
    }

    /// The highlights saved on this page.
    public static func highlights(for page: URL?, in directory: URL = defaultDirectory) -> [PageHighlight] {
        guard let key = SavedLinks.key(page), let host = host(ofKey: key),
              let data = try? Data(contentsOf: file(forHost: host, in: directory)),
              let pages = try? JSONDecoder().decode([String: [PageHighlight]].self, from: data)
        else { return [] }
        return pages[key] ?? []
    }
}
