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
import Model
import Capture

/// Native side of the Safari Web Extension (PRD C7). `background.js` sends
/// `{type: "save", …page capture…}` via `browser.runtime.sendNativeMessage`, and
/// `{type: "selection", url, title, selection}` as text is selected.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any] ?? [:]
        let saved = switch message["type"] as? String {
        case "save": save(message)
        case "selection": note(message)
        default: false
        }

        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: ["ok": saved]]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }

    /// Text just selected on a page: kept, with the page, for the share sheet to find
    /// when Safari shares it as words alone (`RecentSelection`).
    private func note(_ message: [String: Any]) -> Bool {
        let page = PageCapture(dictionary: message)
        guard let url = page.url, let scheme = url.scheme?.lowercased(), ["http", "https", "file"].contains(scheme),
              let quote = page.selection
        else { return false }
        do {
            try RecentSelection(url: url, title: page.title, quote: quote).write()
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
        guard !content.isEmpty else { return false }
        do {
            try CaptureWriter.commit(content, surface: .safariExtension)
            return true
        } catch {
            return false
        }
    }
}
