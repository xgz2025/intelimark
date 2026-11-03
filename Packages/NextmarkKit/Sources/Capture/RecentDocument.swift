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

/// The PDF last opened in Safari (an arXiv paper's, say), with its link. Safari on iPad
/// can share a PDF it shows as nothing at all: no link, no file. Laterwise's Safari
/// extension notes the address of a tab showing a PDF, only such tabs and only the
/// latest, on this device, for a short while; the share sheet saves that link when what
/// Safari shared is empty, as often as it's shared. Never synced.
public struct RecentDocument: Codable, Sendable, Equatable {
    public var url: URL
    public var title: String?
    public var openedAt: Date

    public init(url: URL, title: String?, openedAt: Date = Date()) {
        self.url = url
        self.title = title
        self.openedAt = openedAt
    }

    public static var defaultURL: URL { AppGroup.containerURL.appending(path: "recent-document.json") }

    /// Long enough to read a little and then share it.
    static let lifetime: TimeInterval = 20 * 60

    /// A PDF's address, by its look: a ".pdf" path, or a paper archive's PDF.
    public static func isDocument(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https" || url.scheme == "http", let host = url.host()?.lowercased() else { return false }
        let path = url.path().lowercased()
        return path.hasSuffix(".pdf")
            || (["arxiv.org", "www.arxiv.org", "export.arxiv.org"].contains(host) && path.hasPrefix("/pdf/"))
            || (host == "openreview.net" && path == "/pdf")
    }

    /// Its link, and the PDF itself where Safari could fetch it (signed in where the person
    /// is, which a ticket's link may need), kept beside it.
    public func write(to file: URL = defaultURL, pdf: Data? = nil) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: file, options: .atomic)
        let copy = Self.pdfURL(beside: file)
        if let pdf {
            try pdf.write(to: copy, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: copy)
        }
    }

    static func pdfURL(beside file: URL) -> URL {
        file.deletingLastPathComponent().appending(path: "recent-document.pdf")
    }

    /// The PDF kept with the link, if there is one.
    public static func pdf(beside file: URL = defaultURL) -> URL? {
        let copy = pdfURL(beside: file)
        return FileManager.default.fileExists(atPath: copy.path(percentEncoded: false)) ? copy : nil
    }

    /// The PDF's name from its link ("2026-10-23-bzmQ2PCgl.pdf"), for its file.
    public static func fileName(for url: URL?) -> String {
        let last = url?.lastPathComponent ?? ""
        guard !last.isEmpty, last != "/" else { return "Document.pdf" }
        return last.lowercased().hasSuffix(".pdf") ? last : last + ".pdf"
    }

    /// The PDF just open in Safari, if it's recent. Kept for the while it lasts: the
    /// same PDF may be shared again (after its item was deleted), and Safari again shares
    /// nothing.
    public static func take(from file: URL = defaultURL, now: Date = Date()) -> RecentDocument? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let recent = try? decoder.decode(RecentDocument.self, from: data) else { return nil }
        guard now.timeIntervalSince(recent.openedAt) < lifetime, now >= recent.openedAt.addingTimeInterval(-60) else {
            // Out of date: neither its link nor its copy is kept.
            clear(at: file)
            return nil
        }
        return recent
    }

    /// Forgotten, link and copy: another page is in front in Safari now.
    public static func clear(at file: URL = defaultURL) {
        try? FileManager.default.removeItem(at: file)
        try? FileManager.default.removeItem(at: pdfURL(beside: file))
    }
}

/// Whether Laterwise's Safari extension has ever run on this device: until it has, text
/// shared from Safari comes without its page, and the share sheet says how to turn it on.
/// Paths as the file system spells them: the Mac's App Group folder is in "Group
/// Containers", whose space a URL's own path would spell "%20".
public enum SafariExtensionUse {
    public static var defaultURL: URL { AppGroup.containerURL.appending(path: "safari-extension-used") }

    public static func markUsed(at file: URL = defaultURL) {
        guard !FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data().write(to: file, options: .atomic)
    }

    public static func hasBeenUsed(at file: URL = defaultURL) -> Bool {
        FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
    }
}

extension SharedContent {
    /// Safari's Start Page, in the languages Laterwise speaks: with a PDF open, Safari
    /// may share its name as the title.
    static let startPageTitles: Set<String> = [
        "start page", "startseite", "page de démarrage", "página de inicio", "スタートページ", "起始页", "開始頁面",
    ]

    /// A title that's Safari's Start Page's, not what was shared.
    public mutating func dropStartPageTitle() {
        guard let title, Self.startPageTitles.contains(title.trimmingCharacters(in: .whitespaces).lowercased()) else { return }
        self.title = nil
    }

    /// Nothing shared (Safari on iPad with a PDF), or the PDF alone with no link: the PDF
    /// just open in Safari, when the file is that one by its name. Saved as its link, the
    /// file coming along. Safari on iPad may instead share its Start Page, drawn as a PDF
    /// ("Start Page.pdf"): that file isn't what's shown, and is returned to be removed.
    @discardableResult
    public mutating func useDocument(_ recent: RecentDocument?) -> PayloadFile? {
        guard url == nil, let recent else { return nil }
        // Names without ".pdf" ("2602.11106v1"): an arXiv name's dot isn't an extension's.
        func name(_ text: String) -> String {
            let lowered = text.lowercased()
            return lowered.hasSuffix(".pdf") ? String(lowered.dropLast(4)) : lowered
        }
        let lone = files.count == 1 && text == nil ? files[0].displayName.map(name) : nil
        let sameFile = lone == name(recent.url.lastPathComponent)
        let startPage = lone.map { Self.startPageTitles.contains($0.trimmingCharacters(in: .whitespaces)) } == true
        guard isEmpty || sameFile || startPage else { return nil }
        let dropped = startPage ? files.removeFirst() : nil
        url = recent.url
        title = recent.title ?? (startPage ? nil : title)
        sourceApp = "com.apple.Safari"
        return dropped
    }

    /// Nothing but a name, an arXiv paper's file name ("2602.11106v1.pdf"): its PDF's link.
    public mutating func useArXivName() {
        guard url == nil, files.isEmpty, let name = title?.trimmingCharacters(in: .whitespaces),
              let match = name.wholeMatch(of: #/(\d{4}\.\d{4,5})(v\d+)?(\.pdf)?/#)
        else { return }
        let id = String(match.1) + String(match.2 ?? "")
        url = URL(string: "https://arxiv.org/pdf/" + id)
    }
}
