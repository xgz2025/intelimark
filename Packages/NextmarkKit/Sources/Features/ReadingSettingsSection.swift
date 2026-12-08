//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Model
import Store
import SwiftUI

/// Settings › Reading (Docs/release_1.1.0.md §5.13): where articles open, how often their
/// copies are brought up to date (Pro), whether copies download on cellular, and the room
/// they take, with Remove Offline Copies.
struct ReadingSettingsSection: View {
    /// Where the app keeps each item's files (the Mac's Settings window has no library).
    @Environment(\.itemsDirectory) private var libraryItems
    @Environment(ProAccess.self) private var pro: ProAccess?
    @AppStorage(ArticleOpening.key) private var articleOpening = ArticleOpening.standard
    @AppStorage(CopyUpdates.key) private var updates = CopyUpdates.monthly
    @AppStorage(ReadingCopySettings.cellularKey) private var onCellular = true
    @State private var size: Int64?
    @State private var confirmsRemoval = false
    @State private var isRemoving = false
    @State private var showsPaywall = false

    private var isPro: Bool { pro?.isPro == true }
    private var itemsDirectory: URL? { libraryItems ?? AppGroup.itemsURL }

    var body: some View {
        Section {
            Picker("Open Articles In", selection: $articleOpening) {
                ForEach(ArticleOpening.allCases) { opening in
                    Text(opening.title).tag(opening)
                }
            }
            // Without Pro: Never, with what Pro adds.
            Picker(selection: Binding(get: { isPro ? updates : .never }, set: { value in
                if isPro { updates = value } else if value != .never { showsPaywall = true }
            })) {
                ForEach(CopyUpdates.allCases) { option in
                    Text(option.title).tag(option)
                }
            } label: {
                if isPro {
                    Text("Update Saved Copies")
                } else {
                    Text("Update Saved Copies (Pro)")
                }
            }
            Toggle("Download on Cellular", isOn: $onCellular)
            LabeledContent("Offline Copies") {
                if isRemoving || size == nil {
                    ProgressView().controlSize(.small)
                } else {
                    Text(size ?? 0, format: .byteCount(style: .file))
                }
            }
            Button("Remove Offline Copies…", role: .destructive) { confirmsRemoval = true }
                .disabled(itemsDirectory == nil || (size ?? 0) == 0 || isRemoving)
        } header: {
            Text("Reading")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Laterwise keeps a copy of each article you save, to read without ads or a connection. Offline, articles open in the Reader either way.")
                Text("With Pro, copies are brought up to date on Wi-Fi while charging, and kept in iCloud when original files sync.")
            }
        }
        .task { await measure() }
        .confirmationDialog("Remove Offline Copies?", isPresented: $confirmsRemoval, titleVisibility: .visible) {
            Button("Remove Offline Copies", role: .destructive) {
                Task { await removeCopies() }
            }
        } message: {
            Text("Articles open as pages online until a copy is made again. Your highlights and notes stay.")
        }
        .sheet(isPresented: $showsPaywall) {
            ProPaywallView(feature: .savedCopies)
        }
    }

    private func measure() async {
        guard let itemsDirectory else {
            size = 0
            return
        }
        size = await Task.detached(priority: .utility) { ReadingCopyStorage.size(in: itemsDirectory) }.value
    }

    private func removeCopies() async {
        guard let itemsDirectory else { return }
        isRemoving = true
        // Older articles aren't copied again by themselves; new saves still are.
        UserDefaults.standard.set(Date(), forKey: ReadingCopySettings.removedAtKey)
        _ = await Task.detached(priority: .userInitiated) { ReadingCopyStorage.removeAll(in: itemsDirectory) }.value
        isRemoving = false
        await measure()
    }
}
