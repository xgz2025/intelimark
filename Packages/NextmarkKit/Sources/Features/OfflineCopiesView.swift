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
import SwiftUI

/// Settings › Reading › Offline Copies (Docs/release_1.1.0.md §5.17): every article's copy
/// and PDF on this device, by site, the largest sites first, each with its size. Copies are
/// deleted one by one (swipe, or the context menu), or chosen with Select (on the Mac, as
/// any list's rows are chosen): a whole site, or Select All, then Delete. A copy deleted
/// here isn't made again by itself, only with Make Offline Copy on its item.
struct OfflineCopiesView: View {
    let itemsDirectory: URL
    @Environment(\.dismiss) private var dismiss
    @State private var copies: [ReadingCopyStorage.StoredCopy]?
    @State private var selection = Set<String>()
    @State private var pendingDeletion = Set<String>()
    @State private var confirmsDeletion = false
    @State private var isDeleting = false
    #if os(iOS)
    @State private var editMode: EditMode = .inactive
    #endif

    /// The copies of one site, largest first.
    struct Site: Identifiable {
        let id: String
        let name: String
        let copies: [ReadingCopyStorage.StoredCopy]
        var byteSize: Int64 { copies.reduce(Int64(0)) { $0 + $1.byteSize } }
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Offline Copies")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                .environment(\.editMode, $editMode)
                #endif
                .toolbar { toolbar }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 560, minHeight: 440, idealHeight: 520)
        #endif
        .task { await load() }
        .confirmationDialog("Delete Offline Copies?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await delete(pendingDeletion) }
            }
        } message: {
            Text("This frees \(Self.size(of: pendingDeletion, in: copies ?? [])). They open as pages online until you make a copy again. Your highlights and notes stay.")
        }
    }

    @ViewBuilder
    private var content: some View {
        if let copies, copies.isEmpty {
            ContentUnavailableView(
                "No Offline Copies",
                systemImage: "arrow.down.circle",
                description: Text("Articles and PDFs you save are kept here to read without a connection.")
            )
        } else if let copies {
            List(selection: $selection) {
                Section {
                    LabeledContent("Total") {
                        Text(copies.reduce(Int64(0)) { $0 + $1.byteSize }, format: .byteCount(style: .file))
                    }
                    .selectionDisabled()
                } footer: {
                    Text("A copy you delete isn't downloaded again unless you choose Make Offline Copy on its item.")
                }
                ForEach(Self.sites(of: copies)) { site in
                    Section {
                        ForEach(site.copies) { copy in
                            row(copy)
                        }
                    } header: {
                        header(site)
                    }
                }
            }
            #if os(macOS)
            .onDeleteCommand { ask(selection) }
            .safeAreaInset(edge: .bottom) { macBar(copies) }
            #endif
            .disabled(isDeleting)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func row(_ copy: ReadingCopyStorage.StoredCopy) -> some View {
        HStack(spacing: 12) {
            Image(systemName: copy.isPDF ? "doc.richtext" : "doc.plaintext")
                .foregroundStyle(.secondary)
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(copy.title ?? copy.sourceURL?.absoluteString ?? String(localized: "Untitled"))
                    .lineLimit(2)
                HStack(spacing: 4) {
                    Text(copy.byteSize, format: .byteCount(style: .file))
                    if copy.isPDF {
                        Text(verbatim: "·")
                        Text("PDF")
                    }
                    if let madeAt = copy.madeAt {
                        Text(verbatim: "·")
                        Text(madeAt, format: .dateTime.day().month().year())
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .tag(copy.id)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button("Delete", systemImage: "trash", role: .destructive) { ask([copy.id]) }
        }
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { ask([copy.id]) }
        }
    }

    /// The site's name and the room its copies take; while choosing, a way to choose them all.
    private func header(_ site: Site) -> some View {
        HStack(spacing: 8) {
            Text(site.name)
            Spacer()
            Text(site.byteSize, format: .byteCount(style: .file))
                .monospacedDigit()
            if isSelecting {
                let ids = Set(site.copies.map(\.id))
                let all = ids.isSubset(of: selection)
                Button(all ? LocalizedStringKey("Deselect") : "Select") {
                    if all { selection.subtract(ids) } else { selection.formUnion(ids) }
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.borderless)
                .accessibilityLabel(all ? Text("Deselect \(site.name)") : Text("Select \(site.name)"))
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        #if os(iOS)
        if isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                Button(allSelected ? LocalizedStringKey("Deselect All") : "Select All") { toggleAll() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Cancel") { endSelecting() }
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Text("\(selection.count) Selected")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Delete", role: .destructive) { ask(selection) }
                    .disabled(selection.isEmpty)
            }
        } else {
            ToolbarItem(placement: .topBarLeading) {
                Button("Done") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Select") {
                    withAnimation { editMode = .active }
                }
                .disabled(copies?.isEmpty ?? true)
            }
        }
        #else
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { dismiss() }
        }
        #endif
    }

    #if os(macOS)
    /// Under the list: Select All, how much is chosen, and Delete.
    private func macBar(_ copies: [ReadingCopyStorage.StoredCopy]) -> some View {
        HStack {
            Button(allSelected ? LocalizedStringKey("Deselect All") : "Select All") { toggleAll() }
                .disabled(copies.isEmpty)
            Spacer()
            if !selection.isEmpty {
                Text("\(selection.count) Selected")
                    .foregroundStyle(.secondary)
                Text(Self.size(of: selection, in: copies))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Button("Delete…", role: .destructive) { ask(selection) }
                .disabled(selection.isEmpty)
        }
        .padding(12)
        .background(.bar)
    }
    #endif

    /// Choosing copies: on iPhone and iPad after Select; on the Mac, always, as in any list.
    private var isSelecting: Bool {
        #if os(iOS)
        editMode.isEditing
        #else
        true
        #endif
    }

    private var allSelected: Bool {
        guard let copies, !copies.isEmpty else { return false }
        return selection.count == copies.count
    }

    private func toggleAll() {
        selection = allSelected ? [] : Set((copies ?? []).map(\.id))
    }

    private func endSelecting() {
        selection = []
        #if os(iOS)
        withAnimation { editMode = .inactive }
        #endif
    }

    private func ask(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        pendingDeletion = ids
        confirmsDeletion = true
    }

    private func load() async {
        let directory = itemsDirectory
        copies = await Task.detached(priority: .userInitiated) { ReadingCopyStorage.copies(in: directory) }.value
        selection.formIntersection(Set((copies ?? []).map(\.id)))
    }

    private func delete(_ ids: Set<String>) async {
        isDeleting = true
        let directory = itemsDirectory
        _ = await Task.detached(priority: .userInitiated) { ReadingCopyStorage.remove(itemIDs: ids, in: directory) }.value
        selection.subtract(ids)
        pendingDeletion = []
        await load()
        isDeleting = false
        if copies?.isEmpty ?? true { endSelecting() }
    }

    /// The copies grouped by site (its address), the sites taking the most room first.
    static func sites(of copies: [ReadingCopyStorage.StoredCopy]) -> [Site] {
        let grouped = Dictionary(grouping: copies) { $0.host ?? "" }
        return grouped.map { host, copies in
            let name = copies.lazy.compactMap(\.siteName).first ?? (host.isEmpty ? String(localized: "Other") : host)
            return Site(id: host, name: name, copies: copies.sorted { $0.byteSize > $1.byteSize })
        }
        .sorted { ($0.byteSize, $1.name) > ($1.byteSize, $0.name) }
    }

    /// The room these copies take, in words ("12.3 MB").
    static func size(of ids: Set<String>, in copies: [ReadingCopyStorage.StoredCopy]) -> String {
        let total = copies.filter { ids.contains($0.id) }.reduce(Int64(0)) { $0 + $1.byteSize }
        return total.formatted(.byteCount(style: .file))
    }
}
