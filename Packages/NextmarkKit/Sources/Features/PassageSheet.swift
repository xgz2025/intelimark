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
            // The text fills the sheet (an iPhone's whole screen, an iPad's page, a Mac's
            // window), with its title above and what to do under it: no form row to fit in.
            VStack(alignment: .leading, spacing: 8) {
                Text("Passage")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                TextEditor(text: $passage)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Self.editorBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityLabel(Text("Passage"))
                Text("The page's text, as read from the picture. Delete what you don't want to keep, and fix any word read wrong.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .padding(.horizontal, 4)
                }
            }
            .padding()
            .background(Self.pageBackground)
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
        // A window to read and trim a page's text in, larger if the person makes it so.
        .frame(minWidth: 520, idealWidth: 640, minHeight: 460, idealHeight: 640)
        #else
        // On iPad a page-sized sheet, not the small form sheet; on iPhone the whole screen.
        .presentationSizing(.page)
        #endif
    }

    /// The text's own field, as a form's row.
    private static var editorBackground: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
        #else
        Color(nsColor: .textBackgroundColor)
        #endif
    }

    /// Behind the text, as behind a form's rows.
    private static var pageBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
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
