//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import AppKit
import SwiftUI
import Model
import Capture
import CaptureUI

/// macOS share extension (PRD C3): right-click → Share → Laterwise in Safari,
/// Finder, Photos, Preview and Notes. Same flow as iOS.
final class ShareViewController: NSViewController {
    private let store = EnvelopeStore()
    private let captureID = ULID()
    private let draft = CaptureDraft()

    override var nibName: NSNib.Name? { nil }

    override func loadView() {
        let sheet = CaptureSheet(
            draft: draft,
            onSave: { [weak self] in self?.save() },
            onCancel: { [weak self] in self?.cancel() }
        )
        let hosting = NSHostingView(rootView: sheet)
        hosting.frame = NSRect(x: 0, y: 0, width: 420, height: 380)
        view = hosting
        preferredContentSize = hosting.frame.size
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        Task { await loadContent() }
    }

    private func loadContent() async {
        let inputItems = extensionContext?.inputItems ?? []
        do {
            let payloadDirectory = try store.makePayloadDirectory(for: captureID)
            var content = await ShareItemLoader.load(inputItems: inputItems, payloadDirectory: payloadDirectory)
            // Safari's own Share shares a selection as its words alone (right-click ›
            // Share), and a page as its link alone (the Share button): the words just
            // selected there, as Laterwise's Safari extension noted them with their page,
            // make either a highlight on the page, as the Laterwise button saves it.
            if content.url == nil, content.files.isEmpty, let text = content.text {
                content.attachPage(from: RecentSelection.find(matching: text))
                // Still no page, and the Safari extension has never run here: how to turn it on.
                draft.suggestsSafariExtension = content.url == nil && !SafariExtensionUse.hasBeenUsed()
            } else if let url = content.url, content.selection == nil, content.text == nil, content.files.isEmpty {
                content.attachSelection(RecentSelection.selected(onPage: url))
            }
            draft.content = content
        } catch {
            // Without the shared folder nothing can reach the app; say so rather than pretend.
            draft.error = String(localized: "Laterwise can't save right now: \(error.localizedDescription)")
        }
        draft.isLoading = false
    }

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
