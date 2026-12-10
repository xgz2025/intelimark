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
/// they take, with the list of them to delete from (`OfflineCopiesView`).
struct ReadingSettingsSection: View {
    /// Where the app keeps each item's files (the Mac's Settings window has no library).
    @Environment(\.itemsDirectory) private var libraryItems
    @Environment(ProAccess.self) private var pro: ProAccess?
    @AppStorage(ArticleOpening.key) private var articleOpening = ArticleOpening.standard
    @AppStorage(CopyUpdates.key) private var updates = CopyUpdates.monthly
    @AppStorage(ReadingCopySettings.cellularKey) private var onCellular = true
    @State private var size: Int64?
    @State private var showsCopies = false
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
                if let size {
                    Text(size, format: .byteCount(style: .file))
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            Button("Manage Offline Copies…") { showsCopies = true }
                .disabled(itemsDirectory == nil || (size ?? 0) == 0)
        } header: {
            Text("Reading")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Laterwise keeps a copy of each article you save, and the PDF of each PDF link, to read without ads or a connection. Offline, they open from it either way.")
                Text("With Pro, copies are brought up to date on Wi-Fi while charging, and kept in iCloud when original files sync.")
            }
        }
        .task { await measure() }
        .sheet(isPresented: $showsCopies, onDismiss: { Task { await measure() } }) {
            if let itemsDirectory {
                OfflineCopiesView(itemsDirectory: itemsDirectory)
            }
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
}
