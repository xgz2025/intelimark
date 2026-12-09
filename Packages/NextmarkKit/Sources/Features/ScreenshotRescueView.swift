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
import Photos
#if os(iOS)
import UIKit
#endif
import Model
import Library
import Integrations
import DesignSystem

/// Screenshot Rescue (PRD C9): screenshots sorted into receipts, tickets, recipes,
/// quotes… as they are understood, with one step to clear them out of Photos.
struct ScreenshotRescueView: View {
    let services: LibraryServices
    let controller: RescueController
    @State private var items: [ItemRecord] = []
    @State private var confirmsCleanUp = false
    @State private var cleanUpError: String?
    @State private var isSearching = false
    @State private var isSelecting = false
    @State private var selected: Set<String> = []
    @State private var confirmsTrash = false
    /// The screenshot opened from the grid. Tapping a list row taps every link in it,
    /// so the grid's thumbnails are buttons that open one screenshot here.
    @State private var opened: ItemLink?

    /// The kinds screenshots tend to be, in the order people look for them.
    static let order: [SemanticKind] = [
        .receipt, .ticket, .event, .recipe, .quote, .product, .place, .article, .document, .video, .person, .other,
    ]

    /// The screenshots whose words (title, text read from them, summary) hold the query.
    static func matching(_ items: [ItemRecord], query: String) -> [ItemRecord] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter { item in
            [item.displayTitle, item.ocrText, item.summary, item.note].contains { $0?.localizedStandardContains(query) == true }
        }
    }

    var body: some View {
        let shown = items
        List {
            status
            ForEach(Self.order, id: \.self) { kind in
                let members = shown.filter { $0.semanticKind == kind }
                if !members.isEmpty {
                    Section {
                        ScreenshotSection(
                            kind: kind, items: members, services: services, selection: isSelecting ? $selected : nil
                        ) { opened = $0 }
                    } header: {
                        Label { Text(kind.pluralTitle) } icon: { Image(systemName: kind.symbolName) }
                            .badge(members.count)
                    }
                }
            }
            let unsorted = shown.filter { $0.semanticKind == nil }
            if !unsorted.isEmpty {
                Section {
                    ScreenshotSection(
                        kind: nil, items: unsorted, services: services, selection: isSelecting ? $selected : nil
                    ) { opened = $0 }
                } header: {
                    Label("Still Sorting", systemImage: "hourglass")
                        .badge(unsorted.count)
                }
            }
        }
        .navigationTitle("Screenshots")
        // Search, as Photos has it: a screen of its own with every match, opened over this one.
        .navigationDestination(isPresented: $isSearching) {
            ScreenshotSearchView(services: services, controller: controller)
        }
        .navigationDestination(item: $opened) { link in
            ItemDetailView(itemID: link.id, services: services)
        }
        // "Show All": a link the stack's path holds, so a screenshot opened from it opens
        // on top of it (a page pushed outside the path was dropped when one was).
        .navigationDestination(for: ScreenshotKindLink.self) { link in
            ScreenshotKindPage(link: link, services: services, controller: controller)
        }
        .screenshotSelection(
            isSelecting: $isSelecting, selected: $selected, confirmsTrash: $confirmsTrash, allIDs: shown.map(\.id), items: items,
            services: services, controller: controller
        )
        .toolbar {
            if !isSelecting {
                ToolbarItem(placement: .primaryAction) {
                    Button("Search Screenshots", systemImage: "magnifyingglass") { isSearching = true }
                        .keyboardShortcut("f", modifiers: .command)
                        .disabled(items.isEmpty)
                }
            }
            if controller.inPhotosCount > 0, !controller.isImporting, !isSelecting {
                ToolbarItem(placement: .primaryAction) {
                    Button("Clean Up Photos", systemImage: "trash") { confirmsCleanUp = true }
                }
            }
        }
        .confirmationDialog(
            "Delete \(controller.inPhotosCount) screenshots from Photos?",
            isPresented: $confirmsCleanUp,
            titleVisibility: .visible
        ) {
            Button("Delete from Photos", role: .destructive) {
                Task {
                    do {
                        try await controller.cleanUpPhotos()
                    } catch let error as PHPhotosError where error.code == .userCancelled {
                        // The user said no in the system's own prompt: nothing to report.
                    } catch {
                        cleanUpError = error.localizedDescription
                    }
                }
            }
        } message: {
            Text("They stay in Laterwise, searchable by their text. Photos keeps deleted items in Recently Deleted for 30 days.")
        }
        .alert("Couldn't Delete from Photos", isPresented: Binding(
            get: { cleanUpError != nil },
            set: { if !$0 { cleanUpError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(cleanUpError ?? "")
        }
        .task {
            await controller.refresh()
            for await snapshot in services.items.screenshots().ignoringErrors() {
                items = snapshot
                selected.formIntersection(snapshot.map(\.id))
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch controller.access {
        case .notDetermined:
            Section {
                RescuePitch(count: nil)
                Button("Allow Access to Photos") {
                    Task {
                        await controller.requestAccess()
                        controller.start()
                    }
                }
            }
        case .denied:
            Section {
                Label("Laterwise can't see your photos. Allow access in Settings › Privacy › Photos.", systemImage: "lock")
                    .foregroundStyle(.secondary)
                #if os(iOS)
                if let settings = URL(string: UIApplication.openSettingsURLString) {
                    Link("Open Settings", destination: settings)
                }
                #endif
            }
        case .granted:
            switch controller.phase {
            case .importing(let progress):
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        if progress.total == 0 {
                            Text("Looking for screenshots…")
                        } else {
                            Text("Importing \(progress.done) of \(progress.total)")
                        }
                        ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text("They're sorted as they come in. You can leave the app; the import keeps going.")
                }
            case .failed(let message):
                Section {
                    Label(message, systemImage: "exclamationmark.triangle")
                    Button("Try Again") { controller.start() }
                }
            case .idle, .finished:
                if items.isEmpty {
                    Section {
                        RescuePitch(count: controller.screenshotCount)
                        Button("Sort My Screenshots") { controller.start() }
                            .disabled(controller.screenshotCount == 0)
                    }
                } else if controller.pendingCount > 0 {
                    // A rescue stopped partway (or new screenshots since): pick up the rest.
                    Section {
                        Button("Continue Importing (\(controller.pendingCount) Left)", systemImage: "arrow.down.circle") {
                            controller.start()
                        }
                    }
                }
            }
        }
    }
}

/// "You have 2,341 screenshots. Let's sort them."
struct RescuePitch: View {
    let count: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let count, count > 0 {
                Text("You have \(count) screenshots. Let's sort them.")
                    .font(.headline)
            } else {
                Text("Let's sort your screenshots.")
                    .font(.headline)
            }
            Text("Laterwise reads the text in each one and sorts out the receipts, tickets, recipes and quotes. Everything stays on your devices.")
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

/// "Show All" for one kind of screenshot (nil: those still being sorted).
struct ScreenshotKindLink: Hashable {
    let kind: SemanticKind?
}

/// All the screenshots of one kind, searchable and selectable like the screen above.
private struct ScreenshotKindPage: View {
    let link: ScreenshotKindLink
    let services: LibraryServices
    let controller: RescueController
    @State private var items: [ItemRecord] = []
    @State private var query = ""
    @State private var isSelecting = false
    @State private var selected: Set<String> = []
    @State private var confirmsTrash = false

    var body: some View {
        let shown = ScreenshotRescueView.matching(items, query: query)
        ScrollView {
            if !query.isEmpty, !shown.isEmpty {
                SearchResultsSelection(
                    allIDs: shown.map(\.id), isSelecting: $isSelecting, selected: $selected, confirmsTrash: $confirmsTrash
                )
                .padding(.horizontal)
                .padding(.top, 8)
            }
            ScreenshotGrid(items: shown, services: services, selection: isSelecting ? $selected : nil)
                .padding()
        }
        .overlay {
            if !query.isEmpty, shown.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: Text("Search Screenshots"))
        .navigationTitle(link.kind.map { Text($0.pluralTitle) } ?? Text("Still Sorting"))
        .screenshotSelection(
            isSelecting: $isSelecting, selected: $selected, confirmsTrash: $confirmsTrash, allIDs: shown.map(\.id), items: items,
            services: services, controller: controller
        )
        .task {
            for await snapshot in services.items.screenshots().ignoringErrors() {
                items = snapshot.filter { $0.semanticKind == link.kind }
                selected.formIntersection(items.map(\.id))
            }
        }
    }
}

/// A section's first screenshots, and the rest one tap away. A grid inside a list
/// row is laid out in full, so after a big rescue showing them all here would load
/// thousands of images at once.
private struct ScreenshotSection: View {
    static let previewCount = 24

    let kind: SemanticKind?
    let items: [ItemRecord]
    let services: LibraryServices
    var selection: Binding<Set<String>>?
    let open: (ItemLink) -> Void

    var body: some View {
        ScreenshotGrid(items: Array(items.prefix(Self.previewCount)), services: services, selection: selection, open: open)
        if items.count > Self.previewCount {
            NavigationLink(value: ScreenshotKindLink(kind: kind)) {
                Text("Show All \(items.count)")
            }
        }
    }
}

private struct ScreenshotGrid: View {
    let items: [ItemRecord]
    let services: LibraryServices
    /// While selecting: a tap marks the screenshot instead of opening it.
    var selection: Binding<Set<String>>?
    /// In a list row: opens the screenshot tapped (a link would fire with every other
    /// link in the row). Elsewhere, nil: each thumbnail is its own link.
    var open: ((ItemLink) -> Void)?
    @Environment(\.screenshotRescue) private var rescue

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 8)], spacing: 8) {
            ForEach(items) { item in
                cell(item)
                    .accessibilityLabel(Text(item.displayTitle))
                    .contextMenu {
                        Button("Move to Trash", systemImage: "trash", role: .destructive) {
                            trash(item, alsoFromPhotos: false)
                        }
                        if item.sourceAssetID != nil, rescue != nil {
                            Button("Move to Trash and Delete from Photos", systemImage: "photo.badge.minus", role: .destructive) {
                                trash(item, alsoFromPhotos: true)
                            }
                        }
                    }
            }
        }
        .padding(.vertical, 4)
    }

    private func trash(_ item: ItemRecord, alsoFromPhotos: Bool) {
        trashScreenshots([item], alsoFromPhotos: alsoFromPhotos, services: services, rescue: rescue)
    }

    @ViewBuilder
    private func cell(_ item: ItemRecord) -> some View {
        let thumbnail = ItemThumbnail(url: item.thumbnailURL(in: services.itemsDirectory), symbolName: "camera.viewfinder")
            .id(item.updatedAt)
            .frame(height: 140)
            .frame(maxWidth: .infinity)
        if let selection {
            let isSelected = selection.wrappedValue.contains(item.id)
            Button {
                if isSelected { selection.wrappedValue.remove(item.id) } else { selection.wrappedValue.insert(item.id) }
            } label: {
                thumbnail
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 3)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.black.opacity(0.3)))
                            .padding(6)
                    }
                    .opacity(isSelected ? 0.85 : 1)
            }
            .buttonStyle(.borderless)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        } else if let open {
            Button { open(ItemLink(id: item.id)) } label: { thumbnail }
                .buttonStyle(.borderless)
        } else {
            NavigationLink(value: ItemLink(id: item.id)) { thumbnail }
                .buttonStyle(.plain)
        }
    }
}

/// Screenshots to the Trash, and from Photos too when asked (the system confirms that
/// itself). Taken out of Photos first: once in the Trash they're still known to have
/// come from there, but a cancelled Photos prompt leaves them only trashed.
@MainActor
func trashScreenshots(_ items: [ItemRecord], alsoFromPhotos: Bool, services: LibraryServices, rescue: RescueController?) {
    guard !items.isEmpty else { return }
    if alsoFromPhotos, let rescue {
        let ids = items.map(\.id)
        Task {
            do {
                try await rescue.deleteFromPhotos(itemIDs: ids)
            } catch let error as PHPhotosError where error.code == .userCancelled {
                // Kept in Photos, as the person chose in the system's prompt.
            } catch {
                EditFailure.shared.report(error)
            }
            changeStatus(.trashed, of: items, using: services.items)
        }
    } else {
        changeStatus(.trashed, of: items, using: services.items)
    }
}

extension EnvironmentValues {
    /// Screenshot Rescue, where the device has a photo library: for a screenshot's
    /// "Delete from Photos" wherever it's shown.
    @Entry var screenshotRescue: RescueController? = nil
}

extension View {
    /// Select mode for a screen of screenshots: Select, Select All, and Move to Trash
    /// (from Photos too, if wanted).
    func screenshotSelection(
        isSelecting: Binding<Bool>, selected: Binding<Set<String>>, confirmsTrash: Binding<Bool>, allIDs: [String],
        items: [ItemRecord], services: LibraryServices, controller: RescueController
    ) -> some View {
        modifier(ScreenshotSelection(
            isSelecting: isSelecting, selected: selected, confirmsTrash: confirmsTrash, allIDs: allIDs, items: items,
            services: services, controller: controller
        ))
    }
}

/// Above search results, in the list itself: searching hides the toolbar's Select and
/// its bar of actions, so the results are selected, and moved to the Trash (from Photos
/// too), right here.
private struct SearchResultsSelection: View {
    let allIDs: [String]
    @Binding var isSelecting: Bool
    @Binding var selected: Set<String>
    @Binding var confirmsTrash: Bool

    var body: some View {
        if isSelecting {
            HStack {
                Text("\(selected.count) Selected")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Spacer()
                Button(ButtonTitle.done) {
                    isSelecting = false
                    selected = []
                }
                .buttonStyle(.bordered)
                .foregroundStyle(.primary)
                Button("Move to Trash", systemImage: "trash", role: .destructive) { confirmsTrash = true }
                    .buttonStyle(.borderedProminent)
                    .disabled(selected.isEmpty)
            }
            .controlSize(.small)
        } else {
            Button("Select These \(allIDs.count)", systemImage: "checkmark.circle") {
                selected = Set(allIDs)
                isSelecting = true
            }
        }
    }
}

private struct ScreenshotSelection: ViewModifier {
    @Binding var isSelecting: Bool
    @Binding var selected: Set<String>
    @Binding var confirmsTrash: Bool
    let allIDs: [String]
    let items: [ItemRecord]
    let services: LibraryServices
    let controller: RescueController

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(isSelecting ? ButtonTitle.done : String(localized: "Select")) {
                        isSelecting.toggle()
                        selected = []
                    }
                    .disabled(allIDs.isEmpty && !isSelecting)
                }
                if isSelecting {
                    ToolbarItemGroup(placement: Self.actionsPlacement) {
                        let allSelected = !allIDs.isEmpty && Set(allIDs).isSubset(of: selected)
                        Button(allSelected ? LocalizedStringKey("Deselect All") : "Select All") {
                            selected = allSelected ? [] : Set(allIDs)
                        }
                        .keyboardShortcut("a", modifiers: .command)
                        Spacer()
                        Text("\(selected.count) Selected")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Spacer()
                        Button("Move to Trash", systemImage: "trash", role: .destructive) { confirmsTrash = true }
                            .disabled(selected.isEmpty)
                            .keyboardShortcut(.delete, modifiers: .command)
                    }
                }
            }
            .modifier(ScreenshotTrashPrompt(
                isPresented: $confirmsTrash, isSelecting: $isSelecting, selected: $selected, items: items,
                services: services, controller: controller
            ))
    }

    private static var actionsPlacement: ToolbarItemPlacement {
        #if os(iOS)
        .bottomBar
        #else
        .automatic
        #endif
    }
}

/// "Move N screenshots to the Trash?": from Photos too, or only here. Ends Select mode.
private struct ScreenshotTrashPrompt: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var isSelecting: Bool
    @Binding var selected: Set<String>
    let items: [ItemRecord]
    let services: LibraryServices
    let controller: RescueController

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                "Move \(selected.count) screenshots to the Trash?", isPresented: $isPresented, titleVisibility: .visible
            ) {
                Button("Move to Trash and Delete from Photos", role: .destructive) { trash(alsoFromPhotos: true) }
                Button("Move to Trash Only") { trash(alsoFromPhotos: false) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Deleting them from Photos too frees space there; Photos asks you to confirm and keeps them in Recently Deleted for 30 days.")
            }
    }

    private func trash(alsoFromPhotos: Bool) {
        let chosen = items.filter { selected.contains($0.id) }
        trashScreenshots(chosen, alsoFromPhotos: alsoFromPhotos, services: services, rescue: controller)
        selected = []
        isSelecting = false
    }
}

/// Searching screenshots, as Photos searches. Every match in one grid, with no "Show
/// All" to tap. "Search" and Select at the top; the search field and Cancel at the
/// bottom, Cancel going back to the screen before. Select turns the title into Select
/// All, Select into Cancel, and the bottom Cancel into Trash, grey until a screenshot
/// is chosen; Trash asks before anything is moved.
struct ScreenshotSearchView: View {
    let services: LibraryServices
    let controller: RescueController
    @State private var items: [ItemRecord] = []
    @State private var query = ""
    @State private var isSelecting = false
    @State private var selected: Set<String> = []
    @State private var confirmsTrash = false
    @FocusState private var isFieldFocused: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let isEmptyQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let shown = isEmptyQuery ? [] : ScreenshotRescueView.matching(items, query: query)
        let ids = shown.map(\.id)
        ScrollView {
            // A grid in a scroll view loads its pictures as they come into view, so all
            // the matches can be shown, however many.
            ScreenshotGrid(items: shown, services: services, selection: isSelecting ? $selected : nil)
                .padding(.horizontal)
        }
        .scrollDismissesKeyboard(.immediately)
        .overlay {
            if isEmptyQuery {
                ContentUnavailableView(
                    "Search Screenshots", systemImage: "magnifyingglass",
                    description: Text("Find a screenshot by the words in it.")
                )
            } else if shown.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { header(ids: ids) }
        .safeAreaInset(edge: .bottom, spacing: 0) { searchBar }
        #if os(iOS)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        #endif
        .navigationBarBackButtonHidden(true)
        .modifier(ScreenshotTrashPrompt(
            isPresented: $confirmsTrash, isSelecting: $isSelecting, selected: $selected, items: items,
            services: services, controller: controller
        ))
        // What's chosen stays among what's shown as the words change.
        .onChange(of: ids) { _, ids in selected.formIntersection(ids) }
        .task {
            isFieldFocused = true
            for await snapshot in services.items.screenshots().ignoringErrors() {
                items = snapshot
                selected.formIntersection(snapshot.map(\.id))
            }
        }
    }

    /// "Search" and Select; while selecting, Select All and Cancel.
    private func header(ids: [String]) -> some View {
        HStack {
            if isSelecting {
                let allSelected = !ids.isEmpty && Set(ids).isSubset(of: selected)
                Button(allSelected ? LocalizedStringKey("Deselect All") : "Select All") {
                    selected = allSelected ? [] : Set(ids)
                }
                // A bar's button: in the label's colour on glass, as Photos draws it; the
                // accent is for what's chosen, red only for Trash.
                .buttonStyle(.glass)
                .foregroundStyle(.primary)
                .keyboardShortcut("a", modifiers: .command)
                .disabled(ids.isEmpty)
            } else {
                Text("Search")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            Button(isSelecting ? String(localized: "Cancel") : String(localized: "Select")) {
                isSelecting.toggle()
                selected = []
            }
            .buttonStyle(.glass)
            .foregroundStyle(.primary)
            .disabled(!isSelecting && ids.isEmpty)
        }
        .frame(minHeight: 44)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    /// The search field, and Cancel beside it; while selecting, Trash in Cancel's place.
    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Search Screenshots", text: $query)
                    .focused($isFieldFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                if !query.isEmpty {
                    Button {
                        query = ""
                        isFieldFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("Clear Text"))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: .capsule)
            if isSelecting {
                Button("Move to Trash", systemImage: "trash", role: .destructive) { confirmsTrash = true }
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(selected.isEmpty)
                    .keyboardShortcut(.delete, modifiers: .command)
            } else {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(.primary)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
