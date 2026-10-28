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
            // Text selected in Safari comes with no link: the page it was just selected
            // on, as Laterwise's Safari extension noted it, makes it a highlight there.
            if content.url == nil, content.files.isEmpty, let text = content.text {
                content.attachPage(from: RecentSelection.take(matching: text))
                // Still no page, and the Safari extension has never run here: how to turn it on.
                draft.suggestsSafariExtension = content.url == nil && !SafariExtensionUse.hasBeenUsed()
            }
            // A PDF Safari shares as nothing (on iPad): its name, if it's an arXiv paper's,
            // else the PDF just open in Safari, as the Safari extension noted it.
            content.dropStartPageTitle()
            content.useArXivName()
            let recent = RecentDocument.take()
            if let startPage = content.useDocument(recent) {
                try? FileManager.default.removeItem(at: payloadDirectory.appending(path: startPage.fileName))
            }
            // With the PDF Safari fetched, signed in, when the link is that one: the app's own
            // fetch of a ticket's link may be turned away.
            if let recent, content.url == recent.url, content.files.isEmpty, let copy = RecentDocument.pdf(),
               let data = try? Data(contentsOf: copy),
               let file = try? store.addPayload(data, fileName: "0-" + RecentDocument.fileName(for: recent.url), contentType: .pdf, for: captureID) {
                content.files.append(file)
                content.title = content.title ?? recent.title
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
