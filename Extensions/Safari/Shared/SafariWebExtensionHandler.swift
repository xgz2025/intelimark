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
import SafariServices
import UniformTypeIdentifiers
import Model
import Capture

/// Native side of the Safari Web Extension (PRD C7). `background.js` sends
/// `{type: "save", …page capture…}` via `browser.runtime.sendNativeMessage`, and
/// `{type: "selection", url, title, selection}` as text is selected, and
/// `{type: "document", url, title}` for a tab showing a PDF (`url: null` once another
/// page is in front), and
/// `{type: "page", url, title, description, name}` for the page on screen, and
/// `{type: "highlights", url}` for the highlights saved on a page, to draw them (Pro).
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any] ?? [:]
        SafariExtensionUse.markUsed()
        #if DEBUG
        // Every message, by its kind and site: a question that never arrives shows as missing.
        let kind = message["type"] as? String ?? "-"
        if kind != "highlights", kind != "save" {
            let site = (message["url"] as? String).flatMap { URL(string: $0)?.host() } ?? "-"
            ShareDiagnostics.note("safari \(kind): \(site)")
        }
        #endif
        var reply: [String: Any] = [:]
        switch message["type"] as? String {
        case "save": reply["ok"] = save(message)
        case "selection": reply["ok"] = note(message)
        case "document": reply["ok"] = noteDocument(message)
        case "page": reply["ok"] = notePage(message)
        case "highlights": reply = highlights(message)
        default: reply["ok"] = false
        }

        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: reply]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }

    /// The highlights saved on this page, as the app last wrote them, and whether they're
    /// drawn, and marked on the page, at all (Pro; `HighlightIndex`).
    private func highlights(_ message: [String: Any]) -> [String: Any] {
        let isPro = SavedHighlights.keepsAll()
        guard isPro, let url = (message["url"] as? String).flatMap({ URL(string: $0) }) else {
            #if DEBUG
            ShareDiagnostics.note("safari highlights asked: pro \(isPro)")
            #endif
            return ["ok": true, "pro": isPro, "highlights": [Any]()]
        }
        let highlights = HighlightIndex.highlights(for: url)
        #if DEBUG
        // Its site and how many, never the words.
        ShareDiagnostics.note("safari highlights asked: \(url.host() ?? "-"), pro, \(highlights.count) saved")
        #endif
        return [
            "ok": true, "pro": true, "bar": SavedHighlights.showsColorBar(),
            "highlights": highlights.map(\.dictionary),
        ]
    }

    /// Text just selected on a page: kept, with the page, for the share sheet to find
    /// when Safari shares it as words alone, or the page as its link alone
    /// (`RecentSelection`). `cleared`: the page's text is no longer selected.
    private func note(_ message: [String: Any]) -> Bool {
        if message["cleared"] as? Bool == true {
            guard let url = (message["url"] as? String).flatMap({ URL(string: $0) }) else { return false }
            RecentSelection.clear(onPage: url)
            return true
        }
        let page = PageCapture(dictionary: message)
        guard let url = page.url, let scheme = url.scheme?.lowercased(), ["http", "https", "file"].contains(scheme),
              let quote = page.selection
        else { return false }
        do {
            try RecentSelection(url: url, title: PageHeadline.title(pageTitle: page.title, meta: page.meta), quote: quote).write()
            return true
        } catch {
            return false
        }
    }

    /// A tab showing a PDF: its link, for the share sheet when Safari shares the PDF as
    /// nothing at all (`RecentDocument`).
    private func noteDocument(_ message: [String: Any]) -> Bool {
        // No link: another page is in front, and the PDF before isn't what Safari shares now.
        guard let link = message["url"] as? String else {
            RecentDocument.clear()
            return true
        }
        guard let url = URL(string: link), RecentDocument.isDocument(url) else { return false }
        let title = (message["title"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        do {
            try RecentDocument(url: url, title: title).write()
            return true
        } catch {
            return false
        }
    }

    /// The page on screen: its link, for the share sheet when Safari on iPad shares the
    /// page as its words alone (`RecentPage`).
    private func notePage(_ message: [String: Any]) -> Bool {
        let url = (message["url"] as? String).flatMap { URL(string: $0) }
        guard let url, let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else { return false }
        func text(_ key: String) -> String? {
            (message[key] as? String).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
        }
        // Loaded again: what was selected on it before isn't any more.
        if message["loaded"] as? Bool == true {
            RecentSelection.clear(onPage: url)
        }
        do {
            try RecentPage(url: url, title: text("title"), summary: text("description"), name: text("name")).write()
            return true
        } catch {
            return false
        }
    }

    private func save(_ message: [String: Any]) -> Bool {
        var content = SharedContent()
        content.apply(PageCapture(dictionary: message))
        // Only links that can be opened again: not data:, blob: or browser pages.
        if let scheme = content.url?.scheme?.lowercased(), !["http", "https", "file"].contains(scheme) {
            content.url = nil
        }
        content.sourceApp = "com.apple.Safari"
        // Marked on the page in a colour (Pro).
        if content.selection != nil, let color = message["color"] as? String, SavedHighlights.colors.contains(color) {
            content.highlightColor = color
        }
        guard !content.isEmpty else { return false }
        let id = ULID()
        let store = EnvelopeStore()
        do {
            try CaptureWriter.commit(content, id: id, surface: .safariExtension, store: store)
            // Drawn again if the page is opened before Laterwise is (Pro).
            if let quote = content.selection, let url = content.url, SavedHighlights.keepsAll() {
                try? HighlightIndex.add(
                    PageHighlight(id: "pending-" + id.rawValue, exact: quote.exact, prefix: quote.prefix, suffix: quote.suffix, color: content.highlightColor),
                    for: url
                )
            }
            #if DEBUG
            ShareDiagnostics.note("safari saved: \(content.url?.host() ?? "-"), highlight \(content.selection != nil), page \(content.pageHTML != nil)")
            #endif
            return true
        } catch {
            try? store.discard(id)
            return false
        }
    }

}
