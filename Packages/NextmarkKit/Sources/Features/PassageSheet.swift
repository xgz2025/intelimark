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
import Model
import Capture
import Library

/// A passage of a picture's text (a book page's), kept as a quote of its own: the text
/// read from the picture, trimmed to what's worth keeping. It's saved with where it's
/// from ("Thinking, Fast and Slow · p. 42") and into the page's book group.
struct PassageSheet: View {
    let item: ItemRecord
    let groups: [GroupRecord]
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var passage = ""
    @State private var error: String?

    private var trimmed: String { passage.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    // As tall as the sheet or window allows (an iPhone's, an iPad's, a Mac's),
                    // the rest kept for its title and the words under it.
                    TextEditor(text: $passage)
                        .containerRelativeFrame(.vertical) { length, _ in max(220, length - 240) }
                } header: {
                    Text("Passage")
                } footer: {
                    Text("The page's text, as read from the picture. Delete what you don't want to keep, and fix any word read wrong.")
                }
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Save a Passage")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(trimmed.isEmpty)
                }
            }
            // A picture's text, or a book scan's pages' (a PDF's).
            .onAppear { if passage.isEmpty { passage = item.ocrText ?? item.contentText ?? "" } }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 420)
        #endif
    }

    private func save() {
        // Its book's group where it has one, else the page's first.
        let group = groups.first { $0.emoji == BookPage.emoji } ?? groups.first
        let envelope = CaptureEnvelope(
            id: ULID(), device: DeviceIdentity.current(), surface: .inApp, text: trimmed, userIntent: .reference,
            userNote: String(localized: "From \(item.displayTitle)"), userGroupID: group?.id
        )
        do {
            try services.captureStore.commit(envelope)
        } catch {
            self.error = String(localized: "Couldn't save: \(error.localizedDescription)")
            return
        }
        let refresh = services.refresh
        Task { await refresh() }
        dismiss()
    }
}
