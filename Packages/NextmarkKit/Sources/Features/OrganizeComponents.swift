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
import Library
import DesignSystem

/// An item in a list: opens the item, drags onto a group (PRD G1), and offers
/// Add to Group, Add Action and Done from its context menu.
/// Sheets an item row's menu opens, shown by the screen around the list rather than
/// the row: a row is rebuilt when its item is read again, which would close them.
@MainActor
@Observable
final class RowSheets {
    var addToGroup: ItemLink?
    var addAction: ItemLink?
    var shopPage: ShopPageRequest?
    var documentPage: DocumentPageRequest?
    var paywall: PaywallRequest?
    var reader: ReaderRequest?
}

/// An article's reading copy, opened from its row (§5.13).
struct ReaderRequest: Identifiable {
    let id = UUID()
    let item: ItemRecord
    let document: URL
}

/// The paywall, from the window's root: from a list's row or section it was presented
/// again on every redraw of the list, and flickered as it closed.
struct PaywallRequest: Identifiable {
    let id = UUID()
    /// What the person was trying to do; nil for Pro as a whole (after onboarding).
    let feature: ProFeature?
}

extension EnvironmentValues {
    @Entry var rowSheets: RowSheets? = nil
}

extension ItemLink: Identifiable {}

struct ItemLinkRow: View {
    let item: ItemRecord
    let services: LibraryServices
    /// In a group's list: takes the item out of the group (it stays in the library).
    var removeFromGroup: (() -> Void)?
    @Environment(\.rowSheets) private var rowSheets
    @Environment(\.itemsDirectory) private var itemsDirectory
    @State private var showsAddToGroup = false
    @State private var showsAddAction = false
    @State private var showsShare = false

    /// The article's reading copy, where one is on this device.
    private var readingCopy: URL? {
        guard item.kind == .link, let itemsDirectory else { return nil }
        return ReadingCopy.document(inItemDirectory: itemsDirectory.appending(path: item.id))
    }

    private var link: URL? {
        item.anchorURL ?? item.canonicalURL.flatMap { URL(string: $0) }
    }

    var body: some View {
        NavigationLink(value: ItemLink(id: item.id)) {
            ItemRow(item: item)
        }
        .draggable(item.id)
        .contextMenu {
            if let rowSheets, let readingCopy {
                Button("Open in Reader", systemImage: "doc.plaintext") {
                    rowSheets.reader = ReaderRequest(item: item, document: readingCopy)
                }
            }
            if let link {
                Link(destination: link) {
                    Label("Open in Browser", systemImage: "safari")
                }
                Button("Share…", systemImage: "square.and.arrow.up") { showsShare = true }
                Divider()
            }
            Button("Add to Group…", systemImage: "square.stack") {
                if let rowSheets { rowSheets.addToGroup = ItemLink(id: item.id) } else { showsAddToGroup = true }
            }
            Button("Add Action…", systemImage: "checklist") {
                if let rowSheets { rowSheets.addAction = ItemLink(id: item.id) } else { showsAddAction = true }
            }
            if let removeFromGroup {
                Button("Remove from Group", systemImage: "minus.circle", action: removeFromGroup)
            }
            if item.status != .trashed {
                Button(item.pinned ? "Unpin" : "Pin", systemImage: item.pinned ? "pin.slash" : "pin") {
                    let (items, id, pinned) = (services.items, item.id, !item.pinned)
                    performEdit { try await items.setPinned(pinned, forItem: id) }
                }
            }
            Divider()
            if item.status == .done {
                Button("Mark as Not Done", systemImage: "arrow.uturn.backward") { setStatus(.active) }
            } else {
                Button("Mark as Done", systemImage: "checkmark.circle") { setStatus(.done) }
            }
            Divider()
            Button("Move to Trash", systemImage: "trash", role: .destructive) { setStatus(.trashed) }
        }
        .sharePicker(isPresented: $showsShare, items: link.map { [$0] } ?? [])
        .sheet(isPresented: $showsAddToGroup) {
            AddToGroupSheet(itemIDs: [item.id], services: services)
        }
        .sheet(isPresented: $showsAddAction) {
            NewActionSheet(itemID: item.id, groupID: nil, services: services)
        }
    }

    private func setStatus(_ status: ItemStatus) {
        changeStatus(status, of: [item], using: services.items)
    }
}

/// A checkable action (PRD A1).
struct ActionRow: View {
    let action: ActionRecord
    /// The group or item it's for, under its words (Next Actions).
    var context: String?
    /// A reminder that only says "Read it" (Next Actions): its item's title in its place,
    /// with an icon for what the item is, and the item's price for a product.
    var headline: String?
    var itemStyle: ItemCard.Style?
    var figure: String?
    let onToggle: () -> Void

    private var isDone: Bool { action.status == .done }

    private var isOverdue: Bool {
        guard let due = action.dueAt, !isDone else { return false }
        return due < Calendar.current.startOfDay(for: Date())
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Button(action: onToggle) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isDone ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .padding(4)
            .contentShape(.rect)
            .accessibilityLabel(isDone ? Text("Mark as not done") : Text("Mark as done"))
            .help(isDone ? Text("Mark as not done") : Text("Mark as done"))

            VStack(alignment: .leading, spacing: 3) {
                title
                    .strikethrough(isDone)
                    .foregroundStyle(isDone ? .secondary : .primary)
                if action.dueAt != nil || context != nil || figure != nil {
                    details
                        .font(.caption)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The action's words; for a bare reminder, its item's title after an icon saying
    /// what to do with it (read it, buy it, go to it), on one line.
    @ViewBuilder
    private var title: some View {
        if let headline {
            Label {
                Text(headline).lineLimit(1)
            } icon: {
                Image(systemName: Self.symbol(for: itemStyle))
                    .foregroundStyle(.secondary)
            }
            .labelStyle(.titleAndIcon)
            .accessibilityLabel(Text(verbatim: "\(action.title): \(headline)"))
        } else {
            Text(action.title)
        }
    }

    /// When it rings, or is due, kept whole on its line; then the price, then what it's
    /// for, cut short first.
    private var details: some View {
        HStack(spacing: 6) {
            if let rings = action.remindAt, !isDone {
                Label(Self.when(rings), systemImage: rings > Date() ? "bell" : "bell.slash")
                    .foregroundStyle(rings > Date() ? AnyShapeStyle(.tint) : AnyShapeStyle(.red))
                    .lineLimit(1)
                    .fixedSize()
            } else if let due = action.dueAt {
                Label(due.formatted(.relative(presentation: .named)), systemImage: "calendar")
                    .foregroundStyle(isOverdue ? .red : .secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            if let figure {
                Text(figure)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            if let context {
                Text(context)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .labelStyle(.titleAndIcon)
    }

    /// What to do with an item, by what it is.
    static func symbol(for style: ItemCard.Style?) -> String {
        switch style {
        case .product: "cart"
        case .event: "ticket"
        case .travel: "airplane"
        case .place: "mappin.and.ellipse"
        case .recipe: "fork.knife"
        case .photo: "photo"
        case .receipt: "doc.text"
        case .note: "note.text"
        case .web, .article, .document, nil: "book"
        }
    }

    /// When a reminder rings, short enough for one line: "Today, 20:00", "Tomorrow, 09:30",
    /// "Fri 20:00" within the week, else "Dec 24, 20:00" (and its year, another year's).
    static func when(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let time = date.formatted(.dateTime.hour().minute())
        if calendar.isDate(date, inSameDayAs: now) { return String(localized: "Today, \(time)") }
        if calendar.isDateInTomorrow(date) { return String(localized: "Tomorrow, \(time)") }
        if calendar.isDateInYesterday(date) { return String(localized: "Yesterday, \(time)") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        if (2...6).contains(days) { return date.formatted(.dateTime.weekday(.abbreviated).hour().minute()) }
        if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            return date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
        }
        return date.formatted(.dateTime.year().month(.abbreviated).day().hour().minute())
    }
}

/// A suggested action with one-tap Add and Dismiss (PRD A2).
struct SuggestedActionRow: View {
    let suggestion: SuggestedAction
    let onAdd: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.title)
                if let due = suggestion.dueAt {
                    Label(due.formatted(date: .abbreviated, time: .omitted), systemImage: "calendar")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Button("Add", systemImage: "plus.circle.fill", action: onAdd)
                .labelStyle(.iconOnly)
                .font(.title3)
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .padding(4)
                .contentShape(.rect)
                .help(Text("Add this action"))
            Button("Dismiss", systemImage: "xmark", action: onDismiss)
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .padding(4)
                .contentShape(.rect)
                .help(Text("Don't suggest this again"))
        }
    }
}

/// A new action with an optional due date.
struct NewActionSheet: View {
    let itemID: String?
    let groupID: String?
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var hasDueDate = false
    @State private var dueDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()

    var body: some View {
        NavigationStack {
            Form {
                TextField("Action", text: $title, prompt: Text("What's the next step?"))
                Toggle("Due Date", isOn: $hasDueDate.animation())
                if hasDueDate {
                    DatePicker("Due", selection: $dueDate, displayedComponents: [.date])
                }
            }
            .formStyle(.grouped)
            .navigationTitle("New Action")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { add() }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .frame(minWidth: 360, minHeight: 240)
    }

    private func add() {
        let due: Date? = hasDueDate ? dueDate : nil
        let (actions, title, itemID, groupID) = (services.actions, title, itemID, groupID)
        performEdit { _ = try await actions.add(title: title, dueAt: due, itemID: itemID, groupID: groupID) }
        dismiss()
    }
}

/// Emoji offered for new groups; any emoji can be typed instead.
let groupEmoji = ["🧳", "🍜", "🛒", "🏠", "🎁", "📚", "💼", "🎟️", "🍳", "💡", "🎯", "🌿"]

/// A group's icon: one of the emoji offered, or one typed. What's typed keeps its last
/// emoji and nothing else (`EmojiText`): an icon isn't text.
struct GroupEmojiPicker: View {
    @Binding var emoji: String
    @State private var typed = ""

    var body: some View {
        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
                ForEach(groupEmoji, id: \.self) { candidate in
                    Button {
                        emoji = candidate
                        typed = ""
                    } label: {
                        Text(candidate)
                            .font(.title2)
                            .frame(width: 40, height: 40)
                            .background(candidate == emoji ? AnyShapeStyle(.tint.opacity(0.25)) : AnyShapeStyle(.clear), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(candidate == emoji ? .isSelected : [])
                }
            }
            TextField("Emoji", text: $typed)
                .onChange(of: typed) { _, text in
                    let picked = EmojiText.lastEmoji(in: text) ?? ""
                    if text != picked { typed = picked }
                    if !picked.isEmpty {
                        emoji = picked
                    } else if !groupEmoji.contains(emoji) {
                        // The typed one taken out: no icon.
                        emoji = ""
                    }
                }
        } header: {
            Text("Icon")
        } footer: {
            Text("Or type one emoji.")
        }
        .onAppear {
            // An icon not among those offered was typed: it's shown where it was typed.
            if !emoji.isEmpty, !groupEmoji.contains(emoji) { typed = emoji }
        }
    }
}

/// A new manual group, optionally with items in it (PRD G1).
struct NewGroupSheet: View {
    var itemIDs: [String] = []
    let services: LibraryServices
    var onCreate: (String) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var emoji = groupEmoji[0]

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $title, prompt: Text("Kyoto trip, New desk…"))
                GroupEmojiPicker(emoji: $emoji)
            }
            .formStyle(.grouped)
            .navigationTitle("New Group")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { create() }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .frame(minWidth: 380, minHeight: 320)
    }

    private func create() {
        let (groups, title, emoji, itemIDs) = (services.groups, title, emoji, itemIDs)
        let onCreate = onCreate
        performEdit {
            let id = try await groups.createGroup(title: title, emoji: emoji, itemIDs: itemIDs)
            onCreate(id)
        }
        dismiss()
    }
}

/// Picks a group for some items, or makes a new one.
struct AddToGroupSheet: View {
    let itemIDs: [String]
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var groups: [GroupSummary] = []
    @State private var showsNewGroup = false

    var body: some View {
        NavigationStack {
            List {
                Button {
                    showsNewGroup = true
                } label: {
                    Label("New Group…", systemImage: "plus")
                }
                ForEach(groups) { summary in
                    Button {
                        add(to: summary.id)
                    } label: {
                        GroupLabel(group: summary.group, count: summary.memberCount)
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Add to Group")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task {
                for await summaries in services.groups.summaries().ignoringErrors() {
                    groups = summaries.filter { $0.group.status == .active }
                }
            }
            // Creating the group adds the items, so this sheet is done too; cancelling
            // goes back to the list of groups.
            .sheet(isPresented: $showsNewGroup) {
                NewGroupSheet(itemIDs: itemIDs, services: services) { _ in dismiss() }
            }
        }
        .frame(minWidth: 360, minHeight: 360)
    }

    private func add(to groupID: String) {
        let (groups, itemIDs) = (services.groups, itemIDs)
        performEdit { _ = try await groups.addItems(itemIDs, to: groupID) }
        dismiss()
    }
}

/// Saves from Later to add to a group, those in it already left out: a checkbox
/// before each, and Add for the checked ones. An item may be in several groups.
struct AddItemsSheet: View {
    let groupID: String
    let memberIDs: Set<String>
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var items: [ItemRecord] = []
    @State private var loaded = false
    @State private var chosen = Set<String>()

    var body: some View {
        NavigationStack {
            Group {
                let candidates = items.filter { !memberIDs.contains($0.id) }
                if candidates.isEmpty && loaded {
                    ContentUnavailableView(
                        "Nothing to Add", systemImage: "tray",
                        description: Text("Everything in Later is in this group already.")
                    )
                } else {
                    List(candidates, id: \.listID) { item in
                        Button {
                            if chosen.contains(item.id) { chosen.remove(item.id) } else { chosen.insert(item.id) }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: chosen.contains(item.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(chosen.contains(item.id) ? Color.accentColor : Color.secondary)
                                    .accessibilityHidden(true)
                                ItemRow(item: item)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(chosen.contains(item.id) ? .isSelected : [])
                    }
                }
            }
            .navigationTitle("Add from Later")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(chosen.isEmpty ? LocalizedStringKey("Add") : "Add \(chosen.count)") { add() }
                        .disabled(chosen.isEmpty)
                }
            }
            .task {
                for await snapshot in services.items.inboxItems().ignoringErrors() {
                    items = snapshot
                    loaded = true
                }
            }
        }
        .environment(\.itemsDirectory, services.itemsDirectory)
        .frame(minWidth: 420, minHeight: 480)
    }

    private func add() {
        let (groups, ids, groupID) = (services.groups, Array(chosen), groupID)
        performEdit { _ = try await groups.addItems(ids, to: groupID) }
        dismiss()
    }
}

/// A group's emoji, name and member count.
struct GroupLabel: View {
    let group: GroupRecord
    var count: Int?

    var body: some View {
        HStack {
            Text(group.emoji ?? "📁")
                .accessibilityHidden(true)
            Text(group.displayTitle)
                .lineLimit(1)
            Spacer(minLength: 4)
            if let count {
                Text(count, format: .number)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .contentShape(.rect)
    }
}

extension AsyncThrowingStream where Element: Sendable {
    /// The values until the stream fails; a failed observation just stops updating.
    func ignoringErrors() -> AsyncStream<Element> {
        AsyncStream { continuation in
            let task = Task {
                do {
                    for try await value in self { continuation.yield(value) }
                } catch {}
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
