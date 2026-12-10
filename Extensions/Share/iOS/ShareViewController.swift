//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers
import os
import Model
import Capture
import CaptureUI

/// iOS share extension (PRD C1): collect → choose intent → commit an envelope → done.
/// No AI and no database access here (Docs/architecture.md §2).
final class ShareViewController: UIViewController {
    private let store = EnvelopeStore()
    private let captureID = ULID()
    private let draft = CaptureDraft()

    override func viewDidLoad() {
        super.viewDidLoad()
        let sheet = CaptureSheet(
            draft: draft,
            onSave: { [weak self] in self?.save() },
            onCancel: { [weak self] in self?.cancel() }
        )
        let host = UIHostingController(rootView: sheet)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)

        Task { await loadContent() }
    }

    private func loadContent() async {
        let inputItems = extensionContext?.inputItems ?? []
        do {
            let payloadDirectory = try store.makePayloadDirectory(for: captureID)
            var content = await ShareItemLoader.load(inputItems: inputItems, payloadDirectory: payloadDirectory)
            #if DEBUG
            Self.logShared(inputItems)
            Self.log("as shared", content)
            #endif
            // Text selected in Safari comes with no link: the page it was just selected
            // on, as Laterwise's Safari extension noted it, makes it a highlight there.
            if content.url == nil, content.files.isEmpty, let text = content.text {
                content.attachPage(from: RecentSelection.find(matching: text))
                // Still no page, and the Safari extension has never run here: how to turn it on.
                draft.suggestsSafariExtension = content.url == nil && !SafariExtensionUse.hasBeenUsed()
            }
            // A PDF Safari shares as nothing (on iPad): its name, if it's an arXiv paper's,
            // else the PDF in front in Safari, as the Safari extension noted it, when no
            // page was noted in front after it.
            content.dropStartPageTitle()
            content.useArXivName()
            if let startPage = content.useDocument(RecentDocument.inFront()) {
                try? FileManager.default.removeItem(at: payloadDirectory.appending(path: startPage.fileName))
            }
            // A page Safari shares as its words alone (on iPad, a big shop's): the page just
            // shown, as the Safari extension noted it, when the words are its own.
            content.usePage(RecentPage.take())
            // A page Safari shares as nothing, or its title alone (its page script didn't run
            // in time, on a big page or a tab just opened): the tab in front, as the Safari
            // extension noted it.
            content.useTab(RecentTab.take())
            content.useShownDetails(RecentPage.take())
            // Safari shared the page without its link: Laterwise's Safari extension notes the
            // tab in front and the page on screen, and sends a note again if it wasn't kept
            // (the extension still starting), so a moment for it to arrive.
            if content.url == nil, content.files.isEmpty, content.safariGaveNoLink {
                for _ in 0..<6 where content.url == nil {
                    try? await Task.sleep(for: .milliseconds(500))
                    if let text = content.text { content.attachPage(from: RecentSelection.find(matching: text)) }
                    content.usePage(RecentPage.take())
                    content.useDocument(RecentDocument.inFront())
                    content.useTab(RecentTab.take())
                    content.useShownDetails(RecentPage.take())
                }
                draft.pageLinkMissing = content.url == nil
                if content.url != nil { draft.suggestsSafariExtension = false }
            }
            #if DEBUG
            Self.log("to save", content)
            #endif
            draft.content = content
        } catch {
            // Without the shared folder nothing can reach the app; say so rather than pretend.
            draft.error = String(localized: "Laterwise can't save right now: \(error.localizedDescription)")
        }
        draft.isLoading = false
    }

    #if DEBUG
    /// What Safari or an app shared, in development builds only: each attachment's types
    /// and what came of them, never the words or the address beyond its site.
    private static let logger = Logger(subsystem: "com.veloworkspaces.nextmark", category: "share")

    private static func logShared(_ inputItems: [Any]) {
        for case let item as NSExtensionItem in inputItems {
            let types = (item.attachments ?? []).map { $0.registeredTypeIdentifiers.joined(separator: ",") }.joined(separator: " | ")
            let title = item.attributedTitle?.length ?? 0
            let text = item.attributedContentText?.length ?? 0
            logger.notice("share item: attachments [\(types, privacy: .public)], title \(title) chars, text \(text) chars")
            ShareDiagnostics.note("share item: attachments [\(types)], title \(title) chars, text \(text) chars")
        }
    }

    private static func log(_ stage: String, _ content: SharedContent) {
        let link = content.url?.host() ?? "none"
        let script = content.page == nil ? "none" : "read"
        let text = content.text?.count ?? 0
        let files = content.files.count
        logger.notice("share content \(stage, privacy: .public): link \(link, privacy: .public), page script \(script, privacy: .public), text \(text) chars, files \(files)")
        ShareDiagnostics.note("share content \(stage): link \(link), page script \(script), text \(text) chars, files \(files)")
    }
    #endif

    private func save() {
        guard let content = draft.content else { return }
        do {
            try CaptureWriter.commit(
                content, id: captureID, surface: .shareSheet,
                intent: draft.intent, note: draft.trimmedNote, remindAt: draft.reminderToSave, store: store
            )
            // Words from a Safari page: drawn there again on a reload before Laterwise opens.
            CaptureWriter.keepHighlightForSafari(content, id: captureID)
            // A reading reminder rings even if Laterwise isn't opened before then.
            if let remindAt = draft.reminderToSave {
                let (id, title, context) = (captureID.rawValue, content.title, extensionContext)
                Task {
                    await CaptureReminder.schedule(at: remindAt, itemID: id, title: title)
                    context?.completeRequest(returningItems: nil)
                }
                return
            }
            extensionContext?.completeRequest(returningItems: nil)
        } catch {
            // Closing the sheet would look like a successful save: keep it open and say why.
            draft.error = String(localized: "Couldn't save: \(error.localizedDescription)")
        }
    }

    private func cancel() {
        try? store.discard(captureID)
        extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
    }
}
