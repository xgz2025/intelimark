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
/// `{type: "tab", url, title}` for the tab in front, whatever it shows (`url: null` for
/// one whose address isn't kept), and
/// `{type: "page", url, title, description, name, details}` for the page on screen, and
/// `{type: "highlights", url}` for the highlights saved on a page, to draw them (Pro).
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any] ?? [:]
        SafariExtensionUse.markUsed()
        #if DEBUG
        // Every message, by its kind and site: a question that never arrives shows as missing.
        let kind = message["type"] as? String ?? "-"
        if kind == "save" || kind == "pageUpdate" {
            // Each save as it arrives, by its site and size: one that arrives and is lost shows.
            let size = (message["html"] as? String)?.utf8.count ?? 0
            let site = (message["url"] as? String).flatMap { URL(string: $0)?.host() } ?? "-"
            // How the page was read (toolbar or menu, by message or asked directly, why not).
            let how = (message["diagnosis"] as? String).map { ", \($0)" } ?? ""
            ShareDiagnostics.note("safari \(kind == "save" ? "save" : "page update") arrived: \(site), \(size / 1024) KB of page\(how)")
        } else if kind != "highlights" {
            let site = (message["url"] as? String).flatMap { URL(string: $0)?.host() } ?? "-"
            ShareDiagnostics.note("safari \(kind): \(site)")
        }
        #endif
        var reply: [String: Any] = [:]
        switch message["type"] as? String {
        case "save": reply["ok"] = save(message)
        case "pageUpdate": reply["ok"] = updatePage(message)
        case "selection": reply["ok"] = note(message)
        case "tab": reply["ok"] = noteTab(message)
        case "tapped", "marking": reply["ok"] = true  // logged above
        case "started":
            reply["ok"] = true
            // The extension sends its notes for this log only to a development build.
            #if DEBUG
            reply["debug"] = true
            #else
            reply["debug"] = false
            #endif
        case "save-failed":
            #if DEBUG
            // Why the extension's save didn't arrive: its error, never the page's words.
            ShareDiagnostics.note("safari save didn't arrive: \(message["reason"] as? String ?? "-")")
            #endif
            reply["ok"] = true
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

    /// The tab in front, by its link and title, noted by the extension itself whenever a
    /// tab comes in front or changes (`RecentTab`): for the share sheet when Safari shares
    /// a page with no link at all. A PDF's is its document too (`RecentDocument`); another
    /// page's means the PDF before isn't in front. No link: a tab whose address isn't kept
    /// (a private window's, a browser page) is in front, and nothing before it is.
    private func noteTab(_ message: [String: Any]) -> Bool {
        guard let link = message["url"] as? String, let url = URL(string: link),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme)
        else {
            RecentTab.clear()
            RecentDocument.clear()
            return true
        }
        let title = (message["title"] as? String)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .flatMap { $0.isEmpty ? nil : $0 }
        do {
            try RecentTab(url: url, title: title).write()
            if RecentDocument.isDocument(url) {
                try RecentDocument(url: url, title: title).write()
            } else {
                RecentDocument.clear()
            }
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
            let details = (message["details"] as? [String: Any])?.compactMapValues { $0 as? String }
            try RecentPage(
                url: url, title: text("title"), summary: text("description"), name: text("name"), details: details
            ).write()
            return true
        } catch {
            return false
        }
    }

    /// A saved page as Safari now shows it, with figures drawn since it was saved: for its
    /// reading copy only (`CaptureEnvelope.pageUpdate`), never a save of its own.
    private func updatePage(_ message: [String: Any]) -> Bool {
        var content = SharedContent()
        content.apply(PageCapture(dictionary: message))
        guard let url = content.url, ["http", "https"].contains(url.scheme?.lowercased() ?? ""), content.pageHTML != nil else {
            return false
        }
        content.selection = nil
        content.sourceApp = "com.apple.Safari"
        let id = ULID()
        let store = EnvelopeStore()
        do {
            try CaptureWriter.commit(content, id: id, surface: .safariExtension, pageUpdate: true, store: store)
            return true
        } catch {
            try? store.discard(id)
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
        guard !content.isEmpty else {
            #if DEBUG
            ShareDiagnostics.note("safari save refused: nothing to keep")
            #endif
            return false
        }
        let id = ULID()
        let store = EnvelopeStore()
        do {
            try CaptureWriter.commit(content, id: id, surface: .safariExtension, store: store)
            // Drawn again if the page is opened before Laterwise is (Pro).
            CaptureWriter.keepHighlightForSafari(content, id: id)
            #if DEBUG
            ShareDiagnostics.note("safari saved: \(content.url?.host() ?? "-"), highlight \(content.selection != nil), page \(content.pageHTML != nil)")
            #endif
            return true
        } catch {
            try? store.discard(id)
            #if DEBUG
            ShareDiagnostics.note("safari save failed: \(content.url?.host() ?? "-"), \(error.localizedDescription)")
            #endif
            return false
        }
    }

}
