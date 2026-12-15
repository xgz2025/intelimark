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

/// What a capture surface collected, before the user picks an intent.
public struct SharedContent: Sendable, Equatable {
    public var url: URL?
    public var title: String?
    public var text: String?
    public var selection: TextQuote?
    public var page: PageContext?
    public var files: [PayloadFile]
    public var sourceApp: String?
    /// The colour the selection was marked in, on the page (Pro).
    public var highlightColor: String?
    /// The page as Safari showed it (signed in, past a consent banner), for its reading
    /// copy (Docs/release_1.1.0.md §5.13). Kept beside the envelope, not in it.
    public var pageHTML: String?
    /// Safari shared a page (its page script's item came) but neither its script's results
    /// nor its link: what came instead is its title or words, not the page.
    public var safariGaveNoLink = false

    public init(
        url: URL? = nil,
        title: String? = nil,
        text: String? = nil,
        selection: TextQuote? = nil,
        page: PageContext? = nil,
        files: [PayloadFile] = [],
        sourceApp: String? = nil
    ) {
        self.url = url
        self.title = title
        self.text = text
        self.selection = selection
        self.page = page
        self.files = files
        self.sourceApp = sourceApp
    }

    public var isEmpty: Bool {
        url == nil && (text?.isEmpty ?? true) && selection == nil && files.isEmpty
    }

    public mutating func apply(_ page: PageCapture) {
        url = url ?? page.url
        // The headline the page shows, where its title is one for search engines (Medium's).
        title = PageHeadline.title(pageTitle: page.title, meta: page.meta) ?? title
        // A shop's page titled with its name alone ("Amazon.com"): the product's name as
        // the page shows it.
        if let shown = page.meta["laterwise:name"], title == nil || PageText.namesOnlyTheShop(title) {
            title = shown
        }
        selection = page.selection ?? selection
        pageHTML = page.html ?? pageHTML
        self.page = PageContext(
            canonicalURL: page.canonicalURL,
            language: page.language,
            excerpt: page.excerpt,
            jsonLD: page.jsonLD,
            meta: page.meta.isEmpty ? nil : page.meta
        )
    }

    /// Text that is just a web link (common from apps that share or copy "text")
    /// becomes the URL. A short text with a link in it (a shopping app's "Copy Link":
    /// "【京东】https://3.cn/… 「Tyre 225/45R17」") is that link, named by the text when
    /// it names it plainly; the text stays, for the price it may give.
    public mutating func promoteLinkText() {
        defer {
            if title?.isEmpty ?? true, let text { title = SharedText.title(in: text) }
            if sourceApp == nil, let text { sourceApp = SharedText.app(in: text) }
        }
        guard url == nil, let text else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let link = URL(string: trimmed), link.scheme == "http" || link.scheme == "https", link.host() != nil {
            url = link
            self.text = nil
            return
        }
        guard trimmed.count <= Self.maxLinkTextCharacters, let link = SharedText.firstLink(in: trimmed) else { return }
        url = link
    }

    /// Longer text with a link in it is a note that mentions the link, not a shared link.
    static let maxLinkTextCharacters = 600

    /// A shared file has no title of its own; its name is the best one ("Q3 report").
    public mutating func useFileNameAsTitle() {
        guard title?.isEmpty ?? true, url == nil, let name = files.first?.displayName else { return }
        title = name
    }

    /// Text selected on a page whose URL is known is a highlight: it gets a text
    /// fragment anchor so opening the item scrolls to it (PRD C4, F5).
    public mutating func quoteTextFromPage() {
        guard url != nil, selection == nil, let text, !text.isEmpty else { return }
        selection = TextQuote(exact: text)
        self.text = nil
    }

    public mutating func appendText(_ newText: String) {
        let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        text = text.map { $0 + "\n\n" + trimmed } ?? trimmed
    }
}

/// The dictionary produced by `PageCapture.js` (share extension preprocessing)
/// and by the Safari extension's content script. Both use the same keys.
public struct PageCapture: Sendable, Equatable {
    public var url: URL?
    public var title: String?
    public var selection: TextQuote?
    public var language: String?
    public var canonicalURL: URL?
    public var excerpt: String?
    public var jsonLD: [String]
    public var meta: [String: String]
    /// The page's HTML as shown, without its scripts; nil past `maxHTMLCharacters`.
    public var html: String?

    /// About 2 MB of a page: an article's, with room to spare.
    public static let maxHTMLCharacters = 2_000_000

    public init(dictionary: [String: Any]) {
        url = (dictionary["url"] as? String).flatMap { URL(string: $0) }
        title = Self.nonEmpty(dictionary["title"])
        language = Self.nonEmpty(dictionary["lang"])
        canonicalURL = (dictionary["canonical"] as? String).flatMap { URL(string: $0) }
        excerpt = Self.nonEmpty(dictionary["excerpt"])
        jsonLD = dictionary["jsonLD"] as? [String] ?? []
        meta = (dictionary["meta"] as? [String: Any] ?? [:]).compactMapValues { Self.nonEmpty($0) }
        html = (dictionary["html"] as? String).flatMap { $0.count <= Self.maxHTMLCharacters && !$0.isEmpty ? $0 : nil }
        if let selection = dictionary["selection"] as? [String: Any], let exact = Self.nonEmpty(selection["exact"]) {
            self.selection = TextQuote(
                exact: exact,
                prefix: Self.nonEmpty(selection["prefix"]),
                suffix: Self.nonEmpty(selection["suffix"])
            )
        } else {
            selection = nil
        }
    }

    private static func nonEmpty(_ value: Any?) -> String? {
        guard let string = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !string.isEmpty else {
            return nil
        }
        return string
    }
}

extension CaptureEnvelope {
    public init(
        id: ULID,
        content: SharedContent,
        surface: CaptureSurface,
        intent: Intent?,
        note: String?,
        device: String,
        capturedAt: Date = Date(),
        remindAt: Date? = nil
    ) {
        self.init(
            id: id,
            capturedAt: capturedAt,
            device: device,
            surface: surface,
            sourceApp: content.sourceApp,
            url: content.url,
            title: content.title,
            selection: content.selection,
            text: content.text,
            pageContext: content.page,
            payloadFiles: content.files,
            userIntent: intent,
            userNote: note,
            remindAt: remindAt,
            highlightColor: content.highlightColor
        )
    }
}

/// The one-call path every capture surface uses.
public enum CaptureWriter {
    public static func commit(
        _ content: SharedContent,
        id: ULID = ULID(),
        surface: CaptureSurface,
        intent: Intent? = nil,
        note: String? = nil,
        remindAt: Date? = nil,
        pageUpdate: Bool = false,
        store: EnvelopeStore = EnvelopeStore(),
        device: String = DeviceIdentity.current()
    ) throws {
        var envelope = CaptureEnvelope(
            id: id, content: content, surface: surface, intent: intent, note: note, device: device, remindAt: remindAt
        )
        if pageUpdate { envelope.pageUpdate = true }
        // The page as shown, for its reading copy: written before the envelope, which
        // marks the capture complete. Without it, the page is fetched.
        if let html = content.pageHTML, content.url != nil {
            let directory = try store.makePayloadDirectory(for: id)
            try? Data(html.utf8).write(to: directory.appending(path: ReadingCopy.sourcePageName), options: .atomic)
        }
        try store.commit(envelope)
    }

    /// A highlight just saved from Safari (its extension or the share sheet), kept for the
    /// Safari extension to draw again if the page is reloaded before Laterwise opens and
    /// saves it (Pro; `HighlightIndex.add`). Called by those surfaces, never in tests.
    public static func keepHighlightForSafari(_ content: SharedContent, id: ULID, in directory: URL = HighlightIndex.defaultDirectory) {
        guard let quote = content.selection, let url = content.url, url.scheme?.hasPrefix("http") == true,
              SavedHighlights.keepsAll()
        else { return }
        let highlight = PageHighlight(
            id: "pending-" + id.rawValue, exact: quote.exact, prefix: quote.prefix, suffix: quote.suffix, color: content.highlightColor
        )
        try? HighlightIndex.add(highlight, for: url, in: directory)
    }
}
