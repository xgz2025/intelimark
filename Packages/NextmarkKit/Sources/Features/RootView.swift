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
import Combine
#if os(iOS)
import UIKit
#endif
import Model
import Library
import Moments
import Integrations
import Store

enum SidebarSelection: Hashable {
    case inbox, upcoming, nextActions, review, search, suggestions, screenshots, done, trash, settings
    case group(String)
}

/// Top-level navigation: a sidebar on iPad and Mac that collapses to a stack on
/// iPhone. Groups are listed in the sidebar and accept items dragged onto them (PRD G1).
public struct RootView: View {
    private let services: LibraryServices
    private let navigator: AppNavigator
    private let rescue: RescueController?
    @AppStorage(OnboardingView.completedKey) private var onboarded = false
    @Environment(ProAccess.self) private var pro: ProAccess?
    @State private var selection: SidebarSelection? = .inbox
    @State private var path = NavigationPath()
    /// The Mac's window always opens with its sidebar: left to the system, a window
    /// reopened could come back with it hidden. iPad keeps the system's choice.
    #if os(macOS)
    @State private var columns = NavigationSplitViewVisibility.all
    #else
    @State private var columns = NavigationSplitViewVisibility.automatic
    #endif
    @State private var groups: [GroupSummary] = []
    @State private var suggestionCount = 0
    @State private var openActionCount = 0
    @State private var trashCount = 0
    @State private var laterCount = 0
    /// Products Auto Price Watch checks, for rows to mark (Pro).
    @State private var watchedIDs: Set<String> = []
    @State private var highlightSummaries: [String: HighlightSummary] = [:]
    @State private var rowSheets = RowSheets()
    @State private var showsNewGroup = false
    @State private var showsNewNote = false
    @State private var renamingGroup: GroupRecord?
    @State private var deletingGroup: GroupRecord?
    /// Pro is offered once onboarding's sheet has gone: one sheet can't open as another closes.
    @State private var offersProOnDismiss = false
    /// This window's scene (iPad can have several): a notification tap goes to the
    /// window iOS opened for it.
    @State private var sceneID: String?
    /// Names this window to the menu commands, so only the one in front takes them.
    @State private var windowID = UUID()

    /// - Parameter rescue: Screenshot Rescue, where the device has a photo library to rescue from.
    public init(services: LibraryServices, navigator: AppNavigator = AppNavigator(), rescue: RescueController? = nil) {
        self.services = services
        self.navigator = navigator
        self.rescue = rescue
    }

    public var body: some View {
        observingLibrary(navigation)
            // A good moment for a rating, from anywhere (`ReviewMoment`).
            .requestsReviewWhenDue()
    }

    /// The window: its navigation, sheets and commands. Kept apart from the
    /// observations below so the type checker takes each in reasonable time.
    private var navigation: some View {
        NavigationSplitView(columnVisibility: $columns) {
            sidebar
                #if os(macOS)
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 320)
                #endif
        } detail: {
            NavigationStack(path: $path) {
                detail(for: selection ?? .inbox)
                    .navigationDestination(for: ItemLink.self) { link in
                        ItemDetailView(itemID: link.id, services: services)
                    }
                    .navigationDestination(for: GroupLink.self) { link in
                        GroupDetailView(groupID: link.id, services: services)
                    }
            }
        }
        .environment(\.itemsDirectory, services.itemsDirectory)
        .environment(\.rowSheets, rowSheets)
        .environment(\.screenshotRescue, rescue)
        .environment(\.watchedItemIDs, pro?.isPro == true ? watchedIDs : [])
        .environment(\.highlightSummaries, highlightSummaries)
        .modifier(RowSheetPresenter(rowSheets: rowSheets, services: services))
        .onChange(of: selection) {
            clearPath()
        }
        .sheet(isPresented: Binding(get: { !onboarded }, set: { if !$0 { onboarded = true } }), onDismiss: {
            if offersProOnDismiss {
                offersProOnDismiss = false
                offerProAfterOnboarding()
            }
        }) {
            OnboardingView(rescue: rescue) { startedRescue in
                if startedRescue {
                    // The sort goes on first; Pro once it's done (or at the next launch).
                    selection = .screenshots
                    UserDefaults.standard.set(true, forKey: Self.proPendingKey)
                } else {
                    offersProOnDismiss = true
                }
                onboarded = true
            }
            .interactiveDismissDisabled()
        }
        // Menu commands name the window in front by this focused value; one sent while
        // no window had focus (the Mac's menu bar, a window just reopened) is taken by
        // the window that opens. A plain, unchanging value: the menu is rebuilt
        // whenever it changes.
        .focusedSceneValue(\.libraryWindow, windowID)
        .onChange(of: navigator.command, initial: true) { takeCommand() }
        #if os(iOS)
        .background(SceneReader(id: $sceneID))
        .onChange(of: sceneID) { takeDestination() }
        // The window a tap was for closed before it got there: another one follows it.
        .onReceive(NotificationCenter.default.publisher(for: UIScene.didDisconnectNotification)) { note in
            guard (note.object as? UIScene)?.session.persistentIdentifier != sceneID else { return }
            Task { @MainActor in takeDestination() }
        }
        #endif
        .sheet(isPresented: $showsNewNote) {
            NewNoteSheet(services: services)
        }
        .sheet(item: $renamingGroup) { group in
            RenameGroupSheet(group: group, services: services)
        }
        .confirmationDialog(
            "Delete “\(deletingGroup?.displayTitle ?? "")”?",
            isPresented: Binding(get: { deletingGroup != nil }, set: { if !$0 { deletingGroup = nil } }),
            titleVisibility: .visible,
            presenting: deletingGroup
        ) { group in
            Button("Delete Group", role: .destructive) {
                let (groups, id) = (services.groups, group.id)
                performEdit { try await groups.delete(id) }
            }
        } message: { _ in
            Text("Its items stay in your library. The group's own actions are deleted with it.")
        }
        // `initial`: a notification tap that launched the app arrives before this view.
        .onChange(of: navigator.destination, initial: true) { takeDestination() }
    }

    /// The library's live counts and groups for the sidebar, and its banners.
    private func observingLibrary(_ content: some View) -> some View {
        content
            .task {
                for await summaries in services.groups.summaries(states: [.accepted, .suggested]).ignoringErrors() {
                    groups = summaries.filter { $0.group.state == .accepted }
                    suggestionCount = summaries.count - groups.count
                    // A deleted or merged group leaves the sidebar; don't stay on its empty screen.
                    if case .group(let id) = selection, !groups.contains(where: { $0.id == id }) {
                        selection = .inbox
                    }
                }
            }
            .task {
                for await actions in services.actions.nextActions().ignoringErrors() {
                    openActionCount = actions.count
                }
            }
            .task {
                for await count in services.items.trashCount().ignoringErrors() {
                    trashCount = count
                }
            }
            .task {
                for await count in services.items.inboxCount().ignoringErrors() {
                    laterCount = count
                }
            }
            .task {
                for await ids in services.items.watchedProductIDs().ignoringErrors() {
                    watchedIDs = ids
                }
            }
            .task {
                for await summaries in services.items.highlightSummaries().ignoringErrors() {
                    highlightSummaries = summaries
                }
            }
            .recentChangeBanner(items: services.items)
            .alreadySavedBanner(open: { id in navigator.open(.item(id)) }, offerPro: { navigator.offer($0) })
            // Something saved just showed a Pro feature (the same product from another shop).
            .onChange(of: navigator.paywall) { _, feature in
                guard let feature else { return }
                navigator.paywall = nil
                rowSheets.paywall = PaywallRequest(feature: feature)
            }
            .editFailureAlert()
            // Pro, held back while a first screenshot sort ran: once it's done, or at the
            // next launch if it was left before then.
            .onChange(of: rescue?.isImporting) { _, importing in
                if importing == false { offerPendingPro() }
            }
            .task {
                guard onboarded, UserDefaults.standard.bool(forKey: Self.proPendingKey), rescue?.isImporting != true else { return }
                try? await Task.sleep(for: .seconds(2))
                offerPendingPro()
            }
            .sheet(isPresented: $showsNewGroup) {
                NewGroupSheet(services: services) { id in
                    selection = .group(id)
                }
            }
    }

    private var sidebar: some View {
        List(selection: $selection) {
            Section {
                Label("Later", systemImage: "clock")
                    .badge(laterCount)
                    .tag(SidebarSelection.inbox)
                Label("Upcoming", systemImage: "calendar")
                    .tag(SidebarSelection.upcoming)
                Label("Next Actions", systemImage: "checklist")
                    .badge(openActionCount)
                    .tag(SidebarSelection.nextActions)
                Label("Weekly Review", systemImage: "rectangle.stack")
                    .tag(SidebarSelection.review)
                Label("Search", systemImage: "magnifyingglass")
                    .tag(SidebarSelection.search)
                Label("Settings", systemImage: "gearshape")
                    .tag(SidebarSelection.settings)
                if rescue != nil {
                    Label("Screenshots", systemImage: "camera.viewfinder")
                        .tag(SidebarSelection.screenshots)
                }
            }
            Section("Groups") {
                if suggestionCount > 0 {
                    Label("Suggestions", systemImage: "sparkles")
                        .badge(suggestionCount)
                        .tag(SidebarSelection.suggestions)
                }
                ForEach(groups) { summary in
                    GroupSidebarRow(summary: summary)
                        .tag(SidebarSelection.group(summary.id))
                        .dropDestination(for: String.self) { dropped, _ in
                            // Items drag as their IDs; other text dropped here isn't an item.
                            let ids = dropped.filter { ULID($0) != nil }
                            guard !ids.isEmpty else { return false }
                            let (repository, groupID) = (services.groups, summary.id)
                            Task { @MainActor in
                                do {
                                    _ = try await repository.addItems(ids, to: groupID)
                                } catch {
                                    EditFailure.shared.report(error)
                                }
                            }
                            return true
                        }
                        .contextMenu {
                            Button("Rename…", systemImage: "pencil") { renamingGroup = summary.group }
                            Divider()
                            Button("Delete Group…", systemImage: "trash", role: .destructive) { deletingGroup = summary.group }
                        }
                }
                Button {
                    showsNewGroup = true
                } label: {
                    Label("New Group", systemImage: "plus")
                }
                .buttonStyle(.borderless)
            }
            Section {
                Label("Done", systemImage: "checkmark.circle")
                    .tag(SidebarSelection.done)
                Label("Trash", systemImage: "trash")
                    .badge(trashCount)
                    .tag(SidebarSelection.trash)
            }
        }
        .navigationTitle("Laterwise")
    }

    @ViewBuilder
    private func detail(for selection: SidebarSelection) -> some View {
        switch selection {
        case .inbox:
            InboxView(services: services)
        case .upcoming:
            UpcomingView(services: services)
        case .nextActions:
            NextActionsView(services: services)
        case .review:
            WeeklyReviewView(services: services)
        case .search:
            SearchView(services: services)
        case .suggestions:
            SuggestionsView(services: services)
        case .screenshots:
            if let rescue {
                ScreenshotRescueView(services: services, controller: rescue)
            }
        case .done:
            DoneView(services: services)
        case .trash:
            TrashView(services: services)
        case .settings:
            SettingsView(onChange: services.refresh, onSyncNow: services.syncNow)
        case .group(let id):
            GroupDetailView(groupID: id, services: services)
                .id(id)
        }
    }
}

extension RootView {
    /// Whether this window follows a notification tap: the one iOS opened for it, or any
    /// (the first to see it) when the tap named none or that window has gone. The Mac
    /// has one library window.
    private var takesDestination: Bool {
        #if os(iOS)
        guard let target = navigator.destinationScene, target != sceneID else { return true }
        return !UIApplication.shared.connectedScenes.contains { $0.session.persistentIdentifier == target }
        #else
        true
        #endif
    }

    /// The window it names, else whichever sees it first; taking it clears it, so it runs once.
    private func takeCommand() {
        guard let command = navigator.command, navigator.commandWindow == nil || navigator.commandWindow == windowID else { return }
        navigator.command = nil
        navigator.commandWindow = nil
        perform(command)
    }

    private func takeDestination() {
        guard let destination = navigator.destination, takesDestination else { return }
        navigator.destination = nil
        navigator.destinationScene = nil
        open(destination)
    }

    /// Pro, once, as onboarding ends: what it adds, its prices, Restore, and Not Now.
    /// Free stays whole; not after starting a screenshot rescue, which goes on first.
    private func offerProAfterOnboarding() {
        guard pro?.isPro != true, !UserDefaults.standard.bool(forKey: Self.offeredProKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.offeredProKey)
        let sheets = rowSheets
        Task { @MainActor in
            // The onboarding sheet has gone (this runs from its dismissal); a moment more
            // for the screen under it to settle.
            try? await Task.sleep(for: .milliseconds(300))
            sheets.paywall = PaywallRequest(feature: nil)
        }
    }

    static let offeredProKey = "onboarding.offeredPro"
    static let proPendingKey = "onboarding.proPending"

    private func offerPendingPro() {
        guard UserDefaults.standard.bool(forKey: Self.proPendingKey) else { return }
        UserDefaults.standard.set(false, forKey: Self.proPendingKey)
        offerProAfterOnboarding()
    }

    /// Back to the top of the current screen. Only when something is pushed: navigation
    /// takes one update per frame, and choosing a screen clears it again.
    private func clearPath() {
        if !path.isEmpty { path = NavigationPath() }
    }

    /// A menu command, in this window.
    private func perform(_ command: AppNavigator.Command) {
        switch command {
        case .newNote: showsNewNote = true
        case .newGroup: showsNewGroup = true
        case .search:
            // Already on Search with an item open: back to Search itself.
            clearPath()
            selection = .search
        }
    }

    /// Follows a notification tap (PRD M1, M2).
    private func open(_ destination: MomentDestination) {
        switch destination {
        case .item(let id):
            if selection == nil {
                // On iPhone the detail column isn't showing while the sidebar is. Choosing
                // the Inbox resets the path, so the item goes on after that has happened,
                // once Later has come in: pushed while it's still coming in, Later can be
                // left without its bar (its title and the way back).
                selection = .inbox
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(450))
                    guard selection == .inbox else { return }
                    path.append(ItemLink(id: id))
                }
            } else {
                path.append(ItemLink(id: id))
            }
        case .group(let id):
            clearPath()
            selection = .group(id)
        case .nextActions:
            clearPath()
            selection = .nextActions
        case .weeklyReview:
            clearPath()
            selection = .review
        }
    }
}

private struct GroupSidebarRow: View {
    let summary: GroupSummary

    var body: some View {
        HStack {
            Text(summary.group.emoji ?? "📁")
                .accessibilityHidden(true)
            Text(summary.group.displayTitle)
                .lineLimit(1)
                .foregroundStyle(summary.group.status == .done ? .secondary : .primary)
        }
        .badge(summary.suggestedCount > 0 ? Text("\(summary.suggestedCount) new") : nil)
    }
}

extension FocusedValues {
    /// The library window in front, which takes the menu commands.
    @Entry var libraryWindow: UUID? = nil
}

#if os(iOS)
/// Tells which scene the window this view is in belongs to, once it's in one.
private struct SceneReader: UIViewRepresentable {
    @Binding var id: String?

    func makeUIView(context: Context) -> SceneView {
        let view = SceneView()
        view.isUserInteractionEnabled = false
        view.onChange = { id = $0 }
        return view
    }

    func updateUIView(_ view: SceneView, context: Context) {
        view.onChange = { id = $0 }
    }

    final class SceneView: UIView {
        var onChange: ((String?) -> Void)?
        private var reported: String?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            report()
        }

        /// Again on layout, in case the window had no scene yet when this view moved in.
        override func layoutSubviews() {
            super.layoutSubviews()
            report()
        }

        private func report() {
            guard let id = window?.windowScene?.session.persistentIdentifier, id != reported else { return }
            reported = id
            // After the current update: state can't change during one.
            let handler = onChange
            Task { @MainActor in handler?(id) }
        }
    }
}
#endif

/// The sheets an item row's menu opens (`RowSheets`), from the window's root. Apart from
/// the root's long chain of modifiers, which the compiler can only check in pieces.
private struct RowSheetPresenter: ViewModifier {
    let rowSheets: RowSheets
    let services: LibraryServices

    func body(content: Content) -> some View {
        content
            .sheet(item: Binding(get: { rowSheets.addToGroup }, set: { rowSheets.addToGroup = $0 })) { link in
                AddToGroupSheet(itemIDs: [link.id], services: services)
            }
            .sheet(item: Binding(get: { rowSheets.addAction }, set: { rowSheets.addAction = $0 })) { link in
                NewActionSheet(itemID: link.id, groupID: nil, services: services)
            }
            .sheet(item: Binding(get: { rowSheets.shopPage }, set: { rowSheets.shopPage = $0 })) { request in
                ShopPageSheet(item: request.item, url: request.url, services: services)
            }
            .sheet(item: Binding(get: { rowSheets.documentPage }, set: { rowSheets.documentPage = $0 })) { request in
                DocumentPageSheet(request: request, services: services)
            }
            .sheet(item: Binding(get: { rowSheets.paywall }, set: { rowSheets.paywall = $0 })) { request in
                ProPaywallView(feature: request.feature)
            }
            .readerPresentation(item: Binding(get: { rowSheets.reader }, set: { rowSheets.reader = $0 })) { request in
                ReaderView(item: request.item, document: request.document, services: services)
            }
    }
}
