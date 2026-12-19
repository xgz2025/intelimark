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
#if os(iOS)
import UIKit
import UniformTypeIdentifiers
#endif
import Model
import Capture
import Library

struct InboxView: View {
    let services: LibraryServices
    @State private var items: [ItemRecord] = []
    @State private var errorMessage: String?
    @State private var query = ""
    /// Items the search index finds for `query`: by any word of a saved article, PDF,
    /// screenshot or book page, a highlight or a note, not only by what a row shows.
    @State private var indexMatches: Set<String> = []

    private var captures: CaptureStatus { CaptureStatus.shared }

    var body: some View {
        let shown = query.isEmpty ? items : items.filter { $0.matches(query) || indexMatches.contains($0.id) }
        ItemSelectionList(
            items: shown, services: services, date: \.createdAt, pinsFirst: true, trailingAction: AnyView(AddMenu(services: services))
        ) {
            #if os(iOS)
            CopiedLinkBanner(services: services)
            #else
            // At the top of the list it searches, not in the bar; nothing to search, none.
            if !items.isEmpty {
                ListSearchField(text: $query, prompt: "Search Later")
                    .padding(.top, 4)
                    .padding(.bottom, 8)
            }
            #endif
            if captures.stuckCount > 0 {
                Section {
                    Label(
                        "^[\(captures.stuckCount) save](inflect: true) couldn't be added to your library yet.",
                        systemImage: "exclamationmark.triangle"
                    )
                    if let reason = captures.reason {
                        Text(reason).font(.caption).foregroundStyle(.secondary)
                    }
                    Button("Try Again") {
                        let refresh = services.refresh
                        Task { await refresh() }
                    }
                } footer: {
                    Text("They're kept safe until they can be added. Freeing up storage on this device usually helps.")
                }
            }
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            }
        }
        .overlay {
            if items.isEmpty, captures.stuckCount == 0, errorMessage == nil {
                ContentUnavailableView("Nothing Saved Yet", systemImage: "tray", description: Text(Self.emptyHint))
            } else if !items.isEmpty, shown.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        // Later's own search, as Messages has: Search in the sidebar looks everywhere.
        // On the Mac it heads the list instead (above).
        #if os(iOS)
        .searchable(text: $query, prompt: Text("Search Later"))
        #endif
        .navigationTitle("Later")
        .task(id: query) {
            let found = await Self.indexMatches(for: query, in: services.items)
            if !Task.isCancelled { indexMatches = found }
        }
        .task {
            do {
                for try await snapshot in services.items.inboxItems() {
                    items = snapshot
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// What the search index finds in Later for `text`, after a short pause in typing;
    /// nothing for no text, or once the search has moved on.
    static func indexMatches(for text: String, in repository: ItemRepository) async -> Set<String> {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return [] }
        let query = SearchQuery(text: text, statuses: [.inbox, .active])
        let found = (try? await repository.lexicalMatches(for: query, limit: 500)) ?? []
        return Task.isCancelled ? [] : Set(found)
    }

    static var emptyHint: LocalizedStringKey {
        #if os(macOS)
        "Click + to add a note, link, photo or file. In other apps, click Share and choose Laterwise, or use Quick Capture from the menu bar."
        #else
        "Tap + to add a note, link, photo or file. In other apps, tap Share and choose Laterwise."
        #endif
    }
}

/// Items finished with: out of the Inbox, still in their groups and in Search.
struct DoneView: View {
    let services: LibraryServices
    @State private var items: [ItemRecord] = []

    var body: some View {
        ItemSelectionList(items: items, services: services, date: \.updatedAt) {
            EmptyView()
        }
        .overlay {
            if items.isEmpty {
                ContentUnavailableView(
                    "Nothing Done Yet", systemImage: "checkmark.circle",
                    description: Text("Items you mark as done leave Later and wait here. They stay in their groups and in Search.")
                )
            }
        }
        .navigationTitle("Done")
        .task {
            for await snapshot in services.items.doneItems().ignoringErrors() {
                items = snapshot
            }
        }
    }
}

/// Items by day. Click or tap one to open it; swipe to finish or trash it; or
/// choose Select to act on several at once: a checkbox before each item (on the Mac,
/// ⌘A selects them all and ⌘⌫ moves them to the Trash).
struct ItemSelectionList<Header: View>: View {
    let items: [ItemRecord]
    let services: LibraryServices
    let date: (ItemRecord) -> Date
    /// By the day they're from (Later, Done); else as given (search results, best first).
    var byDay = true
    /// Pinned items first, under Pinned (Later).
    var pinsFirst = false
    /// A button after Select, at the bar's trailing end (Later's +); hidden while selecting.
    var trailingAction: AnyView?
    @ViewBuilder let header: () -> Header
    @State private var selection = Set<String>()
    @State private var isSelecting = false
    @State private var showsAddToGroup = false
    /// Screenshots still in Photos on their way to the Trash: from Photos too?
    @State private var trashing: [ItemRecord] = []
    @Environment(\.screenshotRescue) private var rescue

    private var sections: [DaySection<ItemRecord>] {
        guard byDay else { return [DaySection(id: 0, title: "", items: items)] }
        let pinned = pinsFirst ? items.filter(\.pinned) : []
        let rest = pinned.isEmpty ? items : items.filter { !$0.pinned }
        return (pinned.isEmpty ? [] : [DaySection(id: -1, title: "Pinned", items: pinned)]) + DaySection.sections(of: rest, date: date)
    }

    /// Done items are brought back; everything else is finished.
    private var showsDoneItems: Bool {
        !items.isEmpty && items.allSatisfy { $0.status == .done }
    }

    var body: some View {
        Group {
            #if os(macOS)
            // A stack rather than a List: the Mac's List keeps each row at the height it
            // first had (one line, before the page was read) until the list is rebuilt.
            // Selecting, each row has a checkbox before it, checked or unchecked by a click.
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    header()
                        .padding(.horizontal, 20)
                    ForEach(sections) { section in
                        Section {
                            ForEach(section.items) { item in
                                StackRow {
                                    if isSelecting {
                                        CheckableRow(item: item, isChecked: selection.contains(item.id)) {
                                            if selection.contains(item.id) {
                                                selection.remove(item.id)
                                            } else {
                                                selection.insert(item.id)
                                            }
                                        }
                                    } else {
                                        ItemLinkRow(item: item, services: services)
                                    }
                                }
                            }
                        } header: {
                            if byDay {
                                Text(section.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 6)
                                    .background(.background)
                            }
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            #else
            if isSelecting {
                // A circle before each row, checked when chosen.
                List(selection: $selection) {
                    header()
                    rows(selectable: true)
                }
                .environment(\.editMode, .constant(.active))
            } else {
                List {
                    header()
                    rows(selectable: false)
                }
            }
            #endif
        }
        .toolbar { toolbar }
        .onChange(of: items.map(\.id)) { _, ids in
            selection.formIntersection(ids)
            if ids.isEmpty { isSelecting = false }
        }
        .sheet(isPresented: $showsAddToGroup) {
            AddToGroupSheet(itemIDs: Array(selection), services: services)
        }
        .confirmationDialog(
            "Delete Screenshots from Photos Too?",
            isPresented: Binding(get: { !trashing.isEmpty }, set: { if !$0 { trashing = [] } }),
            titleVisibility: .visible
        ) {
            Button("Move to Trash and Delete from Photos", role: .destructive) { trash(trashing, alsoFromPhotos: true) }
            Button("Move to Trash Only") { trash(trashing, alsoFromPhotos: false) }
            Button("Cancel", role: .cancel) { trashing = [] }
        } message: {
            Text("Screenshots among them are still in Photos. Photos asks you to confirm, and keeps them in Recently Deleted for 30 days.")
        }
    }

    /// To the Trash; a screenshot still in Photos asks first whether to delete it there too.
    private func moveToTrash(_ chosen: [ItemRecord]) {
        if rescue != nil, chosen.contains(where: { $0.sourceAssetID != nil }) {
            trashing = chosen
        } else {
            changeStatus(.trashed, of: chosen, using: services.items)
        }
    }

    private func trash(_ chosen: [ItemRecord], alsoFromPhotos: Bool) {
        let screenshots = chosen.filter { $0.sourceAssetID != nil }
        let others = chosen.filter { $0.sourceAssetID == nil }
        trashScreenshots(screenshots, alsoFromPhotos: alsoFromPhotos, services: services, rescue: rescue)
        if !others.isEmpty { changeStatus(.trashed, of: others, using: services.items) }
        trashing = []
    }

    #if !os(macOS)
    @ViewBuilder
    private func rows(selectable: Bool) -> some View {
        ForEach(sections) { section in
            Section {
                ForEach(section.items, id: \.listID) { item in
                    if selectable {
                        ItemRow(item: item).tag(item.id)
                    } else {
                        ItemLinkRow(item: item, services: services)
                            .swipeActions(edge: .leading) {
                                if item.status == .done {
                                    Button("Not Done", systemImage: "arrow.uturn.backward") {
                                        changeStatus(.active, of: [item], using: services.items)
                                    }
                                    .tint(.blue)
                                } else {
                                    Button("Done", systemImage: "checkmark") {
                                        changeStatus(.done, of: [item], using: services.items)
                                    }
                                    .tint(.green)
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                // Red by tint, not the destructive role: with the role, the icon takes the red of the background.
                                Button("Trash", systemImage: "trash") {
                                    moveToTrash([item])
                                }
                                .tint(.red)
                            }
                    }
                }
            } header: {
                if byDay { Text(section.title) }
            }
        }
    }
    #endif

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if isSelecting {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { endSelecting() }
                    .keyboardShortcut(.cancelAction)
            }
            ToolbarItem(placement: .primaryAction) {
                let allSelected = selection.count == items.count
                Button(allSelected ? LocalizedStringKey("Deselect All") : "Select All") {
                    selection = allSelected ? [] : Set(items.map(\.id))
                }
                .keyboardShortcut("a", modifiers: .command)
            }
            ToolbarItemGroup(placement: Self.bulkPlacement) {
                if showsDoneItems {
                    Button { apply(.active) } label: {
                        Label("Mark as Not Done", systemImage: "arrow.uturn.backward")
                    }
                    .help(Text("Move the selected items back to Later"))
                    .disabled(selection.isEmpty)
                } else {
                    Button { apply(.done) } label: {
                        Label("Mark as Done", systemImage: "checkmark.circle")
                    }
                    .help(Text("Mark the selected items as done: they leave Later and wait in Done"))
                    .disabled(selection.isEmpty)
                }
                Button { showsAddToGroup = true } label: {
                    Label("Add to Group…", systemImage: "square.stack")
                }
                .help(Text("Add the selected items to a group"))
                .disabled(selection.isEmpty)
                #if os(iOS)
                Spacer()
                #endif
                Button(role: .destructive) { apply(.trashed) } label: {
                    Label("Move to Trash", systemImage: "trash")
                }
                .help(Text("Move the selected items to the Trash"))
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(selection.isEmpty)
            }
        } else {
            // One group, Select then the trailing action: "Later … Select +".
            ToolbarItemGroup(placement: .primaryAction) {
                if !items.isEmpty {
                    Button("Select") { isSelecting = true }
                        .help(Text("Choose several items to mark them done, add them to a group or move them to the Trash"))
                }
                if let trailingAction { trailingAction }
            }
        }
    }

    private static var bulkPlacement: ToolbarItemPlacement {
        #if os(iOS)
        .bottomBar
        #else
        .primaryAction
        #endif
    }

    private func apply(_ status: ItemStatus) {
        let chosen = items.filter { selection.contains($0.id) }
        guard !chosen.isEmpty else { return }
        if status == .trashed {
            moveToTrash(chosen)
        } else {
            changeStatus(status, of: chosen, using: services.items)
        }
        endSelecting()
    }

    private func endSelecting() {
        selection = []
        isSelecting = false
    }
}

#if os(macOS)
/// A row to choose in Select mode: a checkbox before it, checked or unchecked by a
/// click anywhere on the row.
private struct CheckableRow: View {
    let item: ItemRecord
    let isChecked: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(isChecked ? Color.accentColor : Color.secondary)
                    .accessibilityHidden(true)
                ItemRow(item: item)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChecked ? .isSelected : [])
    }
}

/// A row in the Mac's item stacks: highlighted under the pointer, a hairline under it.
struct StackRow<Content: View>: View {
    let content: Content
    @State private var isHovered = false

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isHovered ? Color.primary.opacity(0.06) : .clear)
                )
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
            Divider()
                .padding(.leading, 72)
        }
        .padding(.horizontal, 8)
    }
}
#endif

/// Items by when they were saved: Today, Yesterday, This Week, Earlier.
struct DaySection<Element: Identifiable>: Identifiable {
    let id: Int
    let title: LocalizedStringKey
    let items: [Element]

    static func sections(
        of items: [Element], date: (Element) -> Date, now: Date = Date(), calendar: Calendar = .current
    ) -> [DaySection] {
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: today) ?? today
        var buckets: [[Element]] = [[], [], [], []]
        for item in items {
            let day = date(item)
            let index = day >= today ? 0 : day >= yesterday ? 1 : day >= weekAgo ? 2 : 3
            buckets[index].append(item)
        }
        let titles: [LocalizedStringKey] = ["Today", "Yesterday", "This Week", "Earlier"]
        return buckets.indices
            .filter { !buckets[$0].isEmpty }
            .map { DaySection(id: $0, title: titles[$0], items: buckets[$0]) }
    }
}

#if os(macOS)
/// A search field at the top of a list, as Mail and Notes have one over theirs: it
/// filters as you type; Escape or its clear button empties it.
struct ListSearchField: View {
    @Binding var text: String
    let prompt: LocalizedStringKey
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onExitCommand { text = "" }
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear"))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isFocused ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 1.5)
        }
        // ⌘F finds in Later while it's in front; Search in the sidebar looks everywhere.
        .background {
            Button {
                isFocused = true
            } label: {
                EmptyView()
            }
            .keyboardShortcut("f", modifiers: .command)
            .opacity(0)
            .accessibilityHidden(true)
        }
    }
}
#endif

#if os(iOS)
/// Something copied in another app, ready to save with one tap: shopping apps whose
/// share panel has no system Share (Taobao, JD, Shein…) all have "Copy Link". Whether
/// there's something is asked without reading it; it's read only on a tap of the
/// system's Paste button, which iOS always lets read (no "Allow Paste?", which, once
/// declined, would refuse every read after).
struct CopiedLinkBanner: View {
    let services: LibraryServices
    /// The clipboard's change count when its content was saved or dismissed.
    @AppStorage("paste.handledChangeCount") private var handled = -1
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.rowSheets) private var rowSheets
    @State private var hasSomething = false

    var body: some View {
        Group {
            if hasSomething {
                Section {
                    HStack(spacing: 10) {
                        // The question wraps in a longer language; the button keeps its words.
                        Label("Copied a link?", systemImage: "doc.on.clipboard")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        // A link, or text with one in it (a shopping app's "Copy Link").
                        PasteButton(supportedContentTypes: [.url, .plainText]) { providers in
                            Task { @MainActor in
                                var strings: [String] = []
                                for provider in providers {
                                    if let text = await Self.text(from: provider) { strings.append(text) }
                                }
                                save(strings)
                            }
                        }
                        .labelStyle(.titleAndIcon)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                        // The system draws this button, in its colours unless told: in a
                        // list's row that's a gray that looks unavailable. The app's own.
                        .tint(.accentColor)
                        .fixedSize()
                        Button {
                            dismissBanner()
                        } label: {
                            Label("Not Now", systemImage: "xmark")
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("In any app, Share › Copy Link (or Copy), then paste here to save it.")
                }
            }
        }
        .onAppear(perform: check)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { check() }
        }
    }

    /// Whether there's new text or a link on the clipboard: asking doesn't read it. Only
    /// while the app is in front: the clipboard isn't available to it otherwise.
    private func check() {
        guard scenePhase == .active else { return }
        let board = UIPasteboard.general
        hasSomething = board.changeCount != handled && (board.hasURLs || board.hasStrings)
    }

    private func dismissBanner() {
        handled = UIPasteboard.general.changeCount
        hasSomething = false
    }

    /// What was pasted: its text, which copied links come with (and a name or a price
    /// with them), else the link alone.
    private static func text(from provider: NSItemProvider) async -> String? {
        if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            let text = await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
                _ = provider.loadObject(ofClass: String.self) { text, _ in continuation.resume(returning: text) }
            }
            if let text, !text.isEmpty { return text }
        }
        guard provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) else { return nil }
        return await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url?.absoluteString) }
        }
    }

    private func save(_ strings: [String]) {
        let text = strings.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        dismissBanner()
        guard !text.isEmpty else { return }
        var content = SharedContent()
        content.appendText(text)
        content.promoteLinkText()
        let (store, refresh) = (services.captureStore, services.refresh)
        let id = ULID()
        performEdit {
            try CaptureWriter.commit(content, id: id, surface: .inApp, store: store)
            await refresh()
        }
        // Taobao, JD, Pinduoduo: their pages often show a price only to people signed in.
        // The shop's page opens here as soon as the item is in the library (a moment):
        // the person signs in on it if asked, and saves the price it shows, or cancels.
        if let url = content.url, ShopLink.isChineseMarketplace(url), !ShopLink.opensOnlyInApp(url) {
            let (items, sheets) = (services.items, rowSheets)
            Task { @MainActor in
                for _ in 0..<120 {
                    if let item = try? await items.item(id: id.rawValue) {
                        sheets?.shopPage = ShopPageRequest(item: item, url: url)
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(250))
                }
            }
        }
    }
}
#endif
