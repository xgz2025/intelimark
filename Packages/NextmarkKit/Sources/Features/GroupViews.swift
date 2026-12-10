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
import Store
import DesignSystem

/// A group: its Brief, next steps, actions and items (PRD G1–G3, G6, A1, A2, A5).
struct GroupDetailView: View {
    let groupID: String
    let services: LibraryServices
    @State private var detail: GroupDetail?
    @State private var loaded = false
    @State private var newAction = ""
    @State private var showsRename = false
    @State private var showsPlan = false
    @State private var showsDeleteConfirmation = false
    @State private var showsDonePrompt = false
    @State private var outcome = ""
    @State private var showsPaywall = false
    @State private var showsAddItems = false
    @State private var showsAddItemsPaywall = false
    @State private var showsWatchPaywall = false
    @State private var priceSummary: String?
    @State private var checkingPrices: Set<String> = []
    @State private var priceResults: [String: String] = [:]
    @Environment(\.dismiss) private var dismiss
    @Environment(ProAccess.self) private var pro: ProAccess?

    var body: some View {
        Group {
            if let detail {
                content(detail)
            } else if loaded {
                // Deleted here, on another device, or merged into another group.
                ContentUnavailableView("This Group Is Gone", systemImage: "square.stack.3d.up.slash")
            } else {
                ProgressView()
            }
        }
        .task(id: groupID) {
            for await value in services.groups.detail(id: groupID).ignoringErrors() {
                detail = value
                loaded = true
            }
        }
    }

    private func content(_ detail: GroupDetail) -> some View {
        let group = detail.group
        let confirmed = detail.members.filter { $0.membership.locked }
        let suggested = detail.members.filter { $0.membership.isSuggested }
        let isPro = pro?.isPro ?? false
        // Next steps come from the Brief, a Pro feature.
        let suggestions = (isPro ? group.brief?.suggestedActions ?? [] : [])
            .filter { !detail.knownActionTitles.contains($0.title.lowercased()) }
        let shown = group.state == .suggested ? suggested : confirmed
        let products = shown.map(\.item).filter { $0.saveType == .product }
        // Comparing a group's products, their prices side by side, is Pro.
        let compares = products.count >= 2 && isPro
        let offersComparing = products.count >= 2 && !isPro
        // Products are listed once, in Compare; Items has the rest.
        let others = compares ? shown.filter { $0.item.saveType != .product } : shown
        // The person's own groups take saves from Later here (Pro); any group takes
        // them from Later's Select, on Free too.
        let takesItems = (group.kind == .manual || group.kind == .plan) && group.state == .accepted
        return List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    GroupHeader(
                        group: group,
                        memberCount: group.state == .suggested ? suggested.count : confirmed.count,
                        openActionCount: detail.actions.filter { $0.status == .open }.count,
                        priceWatch: isPro && !products.isEmpty ? group.priceWatch : nil
                    )
                    // Check Prices under the name and count, lined up with them, whatever
                    // the name's length: beside it, it left a long name a word per line.
                    // What the check found, right under it.
                    if compares {
                        VStack(alignment: .leading, spacing: 6) {
                            GroupPriceCheckButton(
                                itemIDs: products.map(\.id), services: services, isPro: isPro, summary: $priceSummary
                            )
                            if let priceSummary {
                                Text(priceSummary)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.leading, GroupHeader.textInset)
                        .padding(.bottom, 4)
                    }
                }
            }

            if group.state == .suggested {
                Section {
                    Label("Laterwise found \(suggested.count) saves that seem to belong together.", systemImage: "sparkles")
                        .foregroundStyle(.secondary)
                    ButtonRow {
                        Button("Keep Group", systemImage: "checkmark") { keep() }
                            .buttonStyle(.borderedProminent)
                        Button("Dismiss", systemImage: "xmark") {
                            run { try await services.groups.dismissSuggestion(groupID) }
                            dismiss()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            if compares {
                ComparisonSection(members: products, services: services, checking: $checkingPrices, results: $priceResults) { id in
                    run { try await services.groups.removeItem(id, from: groupID) }
                }
            } else if offersComparing {
                Section {
                    Text("The same product from \(products.count) shops: see their prices side by side, cheapest first, and check them all at once.")
                        .foregroundStyle(.secondary)
                    ProUpsellRow(text: "Compare Prices with Pro", feature: .groupPrices)
                } header: {
                    Text("Compare Prices")
                }
            }

            BriefSection(group: group, hasMembers: !confirmed.isEmpty, isPro: isPro) {
                run {
                    try await services.groups.requestBrief(groupID)
                    await services.refresh()
                }
            }

            if !suggestions.isEmpty && group.status == .active {
                Section("Suggested Next Steps") {
                    ForEach(suggestions, id: \.self) { suggestion in
                        SuggestedActionRow(suggestion: suggestion) {
                            run { _ = try await services.actions.accept(suggestion, groupID: groupID) }
                        } onDismiss: {
                            run { try await services.actions.dismiss(suggestion, groupID: groupID) }
                        }
                    }
                }
            }

            Section("Actions") {
                ForEach(detail.actions) { action in
                    ActionRow(action: action) { toggle(action) }
                        .swipeActions {
                            Button("Delete", systemImage: "trash") {
                                run { try await services.actions.delete(action.id) }
                            }
                            .tint(.red)
                        }
                        .contextMenu {
                            Button("Delete Action", systemImage: "trash", role: .destructive) {
                                run { try await services.actions.delete(action.id) }
                            }
                        }
                }
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    TextField("Add an action", text: $newAction)
                        .onSubmit { addAction() }
                        .submitLabel(.done)
                }
            }

            if !suggested.isEmpty && group.state == .accepted {
                Section {
                    ForEach(suggested, id: \.item.listID) { member in
                        HStack {
                            ItemLinkRow(item: member.item, services: services)
                            Button("Keep in Group", systemImage: "checkmark.circle") {
                                run { try await services.groups.confirmItem(member.item.id, in: groupID) }
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .font(.title3)
                            .help(Text("Keep in this group"))
                            Button("Remove from Group", systemImage: "xmark.circle") {
                                run { try await services.groups.removeItem(member.item.id, from: groupID) }
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .help(Text("Remove from this group"))
                        }
                    }
                } header: {
                    Text("Suggested Items")
                } footer: {
                    Text("New saves that look related. Keep them in the group or remove them.")
                }
            }

            if !others.isEmpty || !compares || takesItems {
                Section {
                    if others.isEmpty && !compares {
                        Label(
                            takesItems ? LocalizedStringKey("No items yet. Add saves from Later, or drag them here.") : "No items yet.",
                            systemImage: "tray"
                        )
                        .foregroundStyle(.secondary)
                    }
                    ForEach(others, id: \.item.listID) { member in
                        ItemLinkRow(item: member.item, services: services, removeFromGroup: {
                            run { try await services.groups.removeItem(member.item.id, from: groupID) }
                        })
                        .swipeActions {
                            Button("Remove", systemImage: "minus.circle") {
                                run { try await services.groups.removeItem(member.item.id, from: groupID) }
                            }
                            .tint(.red)
                        }
                    }
                } header: {
                    HStack {
                        if group.state == .suggested || compares {
                            Text("Items")
                        } else {
                            Text("Items (\(confirmed.count))")
                        }
                        if takesItems {
                            Spacer()
                            Button {
                                if isPro { showsAddItems = true } else { showsAddItemsPaywall = true }
                            } label: {
                                Label("Add Items", systemImage: "plus.circle")
                            }
                            .labelStyle(.titleAndIcon)
                            .buttonStyle(.borderless)
                            .textCase(nil)
                            .help(Text("Choose saves from Later to add to this group"))
                        }
                    }
                }
            }
        }
        #if os(macOS)
        // The Mac's List keeps a row's first height: built again when a member changes
        // (a page read, a price found), so its rows show all they have.
        .id(Self.version(of: shown))
        #endif
        .navigationTitle(group.displayTitle)
        .dropDestination(for: String.self) { dropped, _ in
            let ids = dropped.filter { ULID($0) != nil }
            guard !ids.isEmpty else { return false }
            run { _ = try await services.groups.addItems(ids, to: groupID) }
            return true
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Rename…", systemImage: "pencil") { showsRename = true }
                    if group.isPlan {
                        Button("Edit Plan…", systemImage: "calendar.badge.clock") { showsPlan = true }
                    } else {
                        Button("Make a Plan…", systemImage: "calendar.badge.clock") { showsPlan = true }
                    }
                    if !products.isEmpty {
                        if isPro {
                            Picker(selection: Binding(
                                get: { group.priceWatch ?? .off },
                                set: { watch in
                                    run { try await services.groups.setPriceWatch(watch == .off ? nil : watch, forGroup: groupID) }
                                }
                            )) {
                                Text("Off").tag(PriceWatch.off)
                                Text("Daily").tag(PriceWatch.daily)
                                Text("Weekly").tag(PriceWatch.weekly)
                            } label: {
                                Label("Auto Price Watch", systemImage: "clock.arrow.circlepath")
                            }
                            .pickerStyle(.menu)
                        } else {
                            Button("Auto Price Watch…", systemImage: "clock.arrow.circlepath") { showsWatchPaywall = true }
                        }
                    }
                    if pro?.isPro == true {
                        Button("Write Brief Again", systemImage: "arrow.clockwise") {
                            run {
                                try await services.groups.requestBrief(groupID)
                                await services.refresh()
                            }
                        }
                    }
                    Divider()
                    if group.status == .done {
                        Button("Reopen", systemImage: "arrow.uturn.backward") {
                            run { try await services.groups.setStatus(.active, forGroup: groupID) }
                        }
                    } else {
                        Button("Mark as Done…", systemImage: "checkmark.circle") { showsDonePrompt = true }
                    }
                    Divider()
                    Button("Delete Group…", systemImage: "trash", role: .destructive) { showsDeleteConfirmation = true }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showsPaywall) {
            ProPaywallView(feature: .smartGroups)
        }
        .sheet(isPresented: $showsWatchPaywall) {
            ProPaywallView(feature: .priceWatch)
        }
        .sheet(isPresented: $showsAddItemsPaywall) {
            ProPaywallView(feature: .addFromLater)
        }
        .sheet(isPresented: $showsAddItems) {
            AddItemsSheet(groupID: groupID, memberIDs: Set(detail.members.map(\.item.id)), services: services)
        }
        .sheet(isPresented: $showsRename) {
            RenameGroupSheet(group: group, services: services)
        }
        .sheet(isPresented: $showsPlan) {
            PlanSheet(group: group, services: services)
        }
        .confirmationDialog(
            "Delete “\(group.displayTitle)”?", isPresented: $showsDeleteConfirmation, titleVisibility: .visible
        ) {
            Button("Delete Group", role: .destructive) {
                run { try await services.groups.delete(groupID) }
                dismiss()
            }
        } message: {
            Text("Its items stay in your library. The group's own actions are deleted with it.")
        }
        .alert("Mark “\(group.displayTitle)” as done?", isPresented: $showsDonePrompt) {
            TextField("What came of it? (optional)", text: $outcome)
            Button("Mark as Done") {
                let note = outcome.trimmingCharacters(in: .whitespacesAndNewlines)
                run { try await services.groups.setStatus(.done, forGroup: groupID, outcome: note.isEmpty ? nil : note) }
                outcome = ""
                // Decided (a comparison's product chosen, a plan done): a good moment for a rating.
                ReviewMoment.shared.succeeded()
            }
            Button("Not Now", role: .cancel) {}
        } message: {
            Text("Done groups move to the end of the list with their outcome.")
        }
    }

    static func version(of members: [GroupMember]) -> Int {
        var hasher = Hasher()
        for member in members { hasher.combine(member.item.listID) }
        return hasher.finalize()
    }

    private func addAction() {
        let title = newAction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        newAction = ""
        run { _ = try await services.actions.add(title: title, groupID: groupID) }
    }

    private func toggle(_ action: ActionRecord) {
        let (actions, groupID) = (services.actions, groupID)
        performEdit {
            let completion = try await actions.setDone(action.status != .done, forAction: action.id)
            if completion.finishedGroupID == groupID {
                showsDonePrompt = true
            }
        }
    }

    /// Runs an edit; observation updates the screen, and a failure is reported.
    private func run(_ work: @escaping () async throws -> Void) {
        performEdit(work)
    }

    private func keep() {
        let (groups, limit) = (services.groups, ProAccess.smartGroupLimit(isPro: pro?.isPro ?? false))
        Task {
            do {
                try await groups.acceptSuggestion(groupID, smartGroupLimit: limit)
            } catch is GroupLimitReached {
                showsPaywall = true
            } catch {
                EditFailure.shared.report(error)
            }
        }
    }
}

private struct GroupHeader: View {
    static let tileSize: CGFloat = 56
    static let spacing: CGFloat = 14
    /// Where the name starts: past the emoji tile and the space after it.
    static let textInset = tileSize + spacing

    let group: GroupRecord
    let memberCount: Int
    let openActionCount: Int
    /// Shown only where it applies: Pro, and products in the group.
    let priceWatch: PriceWatch?

    var body: some View {
        HStack(alignment: .top, spacing: Self.spacing) {
            GroupEmojiTile(emoji: group.emoji, size: Self.tileSize)
            VStack(alignment: .leading, spacing: 4) {
                Text(group.displayTitle)
                    .font(.title2.bold())
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text("^[\(memberCount) item](inflect: true)")
                    if openActionCount > 0 {
                        Text(verbatim: "·")
                        Text("^[\(openActionCount) open action](inflect: true)")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                if group.isPlan {
                    HStack(spacing: 6) {
                        if let goal = group.goal, !goal.isEmpty { Text(goal) }
                        if let date = group.targetDate {
                            Label(date.formatted(date: .abbreviated, time: .omitted), systemImage: "calendar")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                if let priceWatch, priceWatch != .off {
                    Label(
                        priceWatch == .daily ? LocalizedStringKey("Watching prices daily") : "Watching prices weekly",
                        systemImage: "eye"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.tint.opacity(0.12), in: .capsule)
                    .help(Text("Auto Price Watch checks this group's products. Change it in the group's menu."))
                }
                if group.status == .done {
                    Label("Done", systemImage: "checkmark.seal.fill")
                        .font(.subheadline)
                        .foregroundStyle(.green)
                    if let outcome = group.outcome, !outcome.isEmpty {
                        Text(outcome).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// The Brief (PRD G3): overview, key points and open questions.
private struct BriefSection: View {
    let group: GroupRecord
    let hasMembers: Bool
    let isPro: Bool
    let onWriteNow: () -> Void

    var body: some View {
        Section {
            if !isPro {
                Text("An overview of this group, its key points, open questions and next steps.")
                    .foregroundStyle(.secondary)
                ProUpsellRow(text: "Get Briefs with Pro", feature: .briefs)
            } else if let brief = group.brief {
                Text(brief.overview)
                if !brief.keyPoints.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(brief.keyPoints, id: \.self) { point in
                            Label(point, systemImage: "smallcircle.filled.circle")
                                .labelStyle(BulletLabelStyle())
                        }
                    }
                }
                if !brief.openQuestions.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Open questions").font(.subheadline.bold())
                        ForEach(brief.openQuestions, id: \.self) { question in
                            Label(question, systemImage: "questionmark.circle")
                        }
                    }
                }
            } else if hasMembers {
                Text("The brief will be written shortly.")
                    .foregroundStyle(.secondary)
                Button("Write Brief Now", systemImage: "sparkles", action: onWriteNow)
            } else {
                Text("Add items to get a brief: an overview, key points and next steps.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Brief")
        } footer: {
            if isPro, let brief = group.brief {
                if brief.isProvisional {
                    Text("A quick summary. It's rewritten with Apple Intelligence when available.")
                } else if let updated = group.briefUpdatedAt {
                    Text("Written with Apple Intelligence \(updated.formatted(.relative(presentation: .named))).")
                }
            }
        }
    }
}

private struct BulletLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.icon
                .font(.system(size: 6))
                .foregroundStyle(.secondary)
            configuration.title
        }
    }
}

struct RenameGroupSheet: View {
    let group: GroupRecord
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var emoji: String

    // Set before the sheet first draws, so the icon picker starts on the group's icon.
    init(group: GroupRecord, services: LibraryServices) {
        self.group = group
        self.services = services
        _title = State(initialValue: group.displayTitle)
        _emoji = State(initialValue: group.emoji ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $title)
                GroupEmojiPicker(emoji: $emoji)
            }
            .formStyle(.grouped)
            .navigationTitle("Rename Group")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let (groups, id, title, emoji) = (services.groups, group.id, title, EmojiText.lastEmoji(in: emoji) ?? "")
                        performEdit { try await groups.rename(id, to: title, emoji: emoji) }
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .frame(minWidth: 380, minHeight: 360)
    }
}

/// Turns a group into a plan with a goal and a date (PRD G6).
private struct PlanSheet: View {
    let group: GroupRecord
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var goal = ""
    @State private var hasDate = true
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            Form {
                TextField("Goal", text: $goal, prompt: Text("Trip to Kyoto, Pick a new desk…"))
                Toggle("Date", isOn: $hasDate.animation())
                if hasDate {
                    DatePicker("Date", selection: $date, displayedComponents: [.date])
                }
            }
            .formStyle(.grouped)
            .navigationTitle(group.isPlan ? Text("Edit Plan") : Text("Make a Plan"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let target: Date? = hasDate ? date : nil
                        let (groups, id, goal) = (services.groups, group.id, goal)
                        performEdit { try await groups.makePlan(id, goal: goal, targetDate: target) }
                        dismiss()
                    }
                }
            }
            .onAppear {
                goal = group.goal ?? ""
                hasDate = group.targetDate != nil || !group.isPlan
                date = group.targetDate ?? Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
            }
        }
        .frame(minWidth: 360, minHeight: 240)
    }
}

/// Groups Laterwise proposes (PRD G2): each a card with a glimpse of its saves, to
/// keep, open or dismiss.
struct SuggestionsView: View {
    let services: LibraryServices
    @State private var suggestions: [SuggestionPreview] = []
    @State private var loaded = false
    @State private var showsPaywall = false
    @State private var query = ""
    @Environment(ProAccess.self) private var pro: ProAccess?

    /// Groups whose name holds the query, or with a save that matches it.
    private var shown: [SuggestionPreview] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return suggestions }
        return suggestions.filter { suggestion in
            suggestion.group.displayTitle.localizedStandardContains(query) || suggestion.items.contains { $0.matches(query) }
        }
    }

    var body: some View {
        let shown = self.shown
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !suggestions.isEmpty, query.isEmpty {
                    Text("Saves that seem to belong together. Keep a group to follow it in the sidebar, or dismiss it.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                // As many columns as the window has room for: one on a phone, two or
                // three on a Mac or an unfolded iPhone Duo, never a narrow strip.
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320, maximum: 640), spacing: 16, alignment: .top)], alignment: .leading, spacing: 16) {
                    ForEach(shown) { suggestion in
                        SuggestionCard(suggestion: suggestion, query: query) {
                            keep(suggestion.id)
                        } onDismiss: {
                            dismissSuggestion(suggestion.id)
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay {
            if loaded, suggestions.isEmpty {
                ContentUnavailableView(
                    "No Suggestions", systemImage: "sparkles",
                    description: Text("As you save more, Laterwise proposes groups of related items here.")
                )
            } else if !suggestions.isEmpty, shown.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: Text("Search Groups and Items"))
        .animation(.default, value: suggestions.map(\.id))
        .navigationTitle("Suggested Groups")
        .sheet(isPresented: $showsPaywall) {
            ProPaywallView(feature: .smartGroups)
        }
        .task {
            for await previews in services.groups.suggestionPreviews().ignoringErrors() {
                suggestions = previews
                loaded = true
            }
        }
    }
}

/// One suggested group: what it is, a few of its saves, and Keep or Dismiss.
private struct SuggestionCard: View {
    let suggestion: SuggestionPreview
    /// While searching: the saves that match come first.
    var query = ""
    let onKeep: () -> Void
    let onDismiss: () -> Void
    @Environment(\.itemsDirectory) private var itemsDirectory

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(value: GroupLink(id: suggestion.id)) {
                HStack(spacing: 12) {
                    GroupEmojiTile(emoji: suggestion.group.emoji, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(suggestion.group.displayTitle)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        Text("^[\(suggestion.itemCount) save](inflect: true)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(glimpse) { item in
                    HStack(spacing: 8) {
                        thumbnail(of: item)
                            .frame(width: 28, height: 28)
                        Text(item.card.title)
                            .font(.subheadline)
                            .lineLimit(1)
                    }
                }
                if suggestion.itemCount > glimpse.count {
                    Text("and \(suggestion.itemCount - glimpse.count) more")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 36)
                }
            }

            ButtonRow {
                Button("Keep Group", systemImage: "checkmark", action: onKeep)
                    .buttonStyle(.borderedProminent)
                Button("Dismiss", systemImage: "xmark", action: onDismiss)
                    .buttonStyle(.bordered)
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.fill.quinary, in: .rect(cornerRadius: 16, style: .continuous))
        .contextMenu {
            Button("Keep Group", systemImage: "checkmark", action: onKeep)
            Button("Dismiss", systemImage: "xmark", role: .destructive, action: onDismiss)
        }
    }

    /// The newest few saves; searching, those that match first.
    private var glimpse: [ItemRecord] {
        let items = query.isEmpty ? suggestion.items
            : suggestion.items.filter { $0.matches(query) } + suggestion.items.filter { !$0.matches(query) }
        return Array(items.prefix(4))
    }

    @ViewBuilder
    private func thumbnail(of item: ItemRecord) -> some View {
        let card = item.card
        if let url = item.typedFields?.product?.imageURL.flatMap(URL.init(string:))
            ?? item.heroImageURL.flatMap(URL.init(string:))
            ?? item.thumbnailURL(in: itemsDirectory) {
            ItemThumbnail(url: url, symbolName: card.style.symbolName(for: item.kind))
        } else {
            Image(systemName: card.style.symbolName(for: item.kind))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.quaternary, in: .rect(cornerRadius: 8, style: .continuous))
        }
    }
}

/// A group's emoji on a softly tinted square.
struct GroupEmojiTile: View {
    let emoji: String?
    var size: CGFloat = 44

    var body: some View {
        Text(emoji ?? "📁")
            .font(.system(size: size * 0.55))
            .frame(width: size, height: size)
            .background(.tint.opacity(0.12), in: .rect(cornerRadius: size * 0.27, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension SuggestionsView {
    private func keep(_ id: String) {
        let groups = services.groups
        let limit = ProAccess.smartGroupLimit(isPro: pro?.isPro ?? false)
        Task {
            do {
                try await groups.acceptSuggestion(id, smartGroupLimit: limit)
            } catch is GroupLimitReached {
                showsPaywall = true
            } catch {
                EditFailure.shared.report(error)
            }
        }
    }

    private func dismissSuggestion(_ id: String) {
        let groups = services.groups
        performEdit { try await groups.dismissSuggestion(id) }
    }
}

/// Navigates to a group's screen from inside a stack.
struct GroupLink: Hashable {
    let id: String
}
