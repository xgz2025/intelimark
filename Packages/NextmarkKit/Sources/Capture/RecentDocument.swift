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

/// The PDF in front in Safari (an arXiv paper's, say), with its link. Safari on iPhone and
/// iPad shares a PDF it shows as nothing at all: no link, no file, since it runs no share
/// script in it. Laterwise's Safari extension notes the address of the tab in front when
/// it shows a PDF, and forgets it when another page comes in front; the page on screen,
/// noted as it's shown or used (`RecentPage`), also says the PDF no longer is. The share
/// sheet saves the PDF's link when what Safari shared is empty and nothing was noted after
/// it (`inFront`), as often as it's shared. On this device only, never synced.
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

    /// A bound in case Safari said nothing of a page shown since (it can quit the extension
    /// unseen): a paper read for a long while, then shared. What's in front is told by
    /// what was noted after it, not by this.
    static let lifetime: TimeInterval = 3 * 60 * 60

    /// A PDF's address, by its look: a ".pdf" path, or a paper archive's PDF.
    public static func isDocument(_ url: URL?) -> Bool {
        PDFLink.isPDF(url)
    }

    /// Its link and title only: Laterwise fetches the PDF itself when it's saved.
    public func write(to file: URL = defaultURL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: file, options: .atomic)
        // A copy an earlier version kept beside it, of some PDF before.
        try? FileManager.default.removeItem(at: Self.formerCopy(beside: file))
    }

    /// Where earlier versions kept a copy of the PDF, which Safari fetched.
    static func formerCopy(beside file: URL) -> URL {
        file.deletingLastPathComponent().appending(path: "recent-document.pdf")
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
            // Out of date: not kept.
            clear(at: file)
            return nil
        }
        return recent
    }

    /// The PDF noted in front, if what Safari's extension noted last is still that PDF:
    /// the tab in front (`RecentTab`) or the page on screen (`RecentPage`), whichever was
    /// noted later. Another address noted after it means another page is in front now. A
    /// PDF shown again is noted again, after that page.
    public static func inFront(
        from file: URL = defaultURL,
        pageFile: URL = RecentPage.defaultURL,
        tabFile: URL = RecentTab.defaultURL,
        now: Date = Date()
    ) -> RecentDocument? {
        guard let recent = take(from: file, now: now) else { return nil }
        let later: [(url: URL, at: Date)] = [
            RecentTab.take(from: tabFile, now: now).map { ($0.url, $0.shownAt) },
            RecentPage.take(from: pageFile, now: now).map { ($0.url, $0.shownAt) },
        ].compactMap { $0 }.filter { $0.at >= recent.openedAt }
        guard let latest = later.max(by: { $0.at < $1.at }) else { return recent }
        return RecentSelection.samePage(latest.url, recent.url) ? recent : nil
    }

    /// Forgotten: another page is in front in Safari now.
    public static func clear(at file: URL = defaultURL) {
        try? FileManager.default.removeItem(at: file)
        try? FileManager.default.removeItem(at: formerCopy(beside: file))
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
