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
#endif
import Model
import Library
import Moments
import Integrations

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
    @State private var selection: SidebarSelection? = .inbox
    @State private var path = NavigationPath()
    @State private var groups: [GroupSummary] = []
    @State private var suggestionCount = 0
    @State private var openActionCount = 0
    @State private var trashCount = 0
    @State private var laterCount = 0
    @State private var rowSheets = RowSheets()
    @State private var showsNewGroup = false
    @State private var showsNewNote = false
    @State private var renamingGroup: GroupRecord?
    @State private var deletingGroup: GroupRecord?
    /// Whether this is the window the person is using: with several (iPad), a
    /// notification tap goes to that one only.
    @State private var isKeyWindow = false

    /// - Parameter rescue: Screenshot Rescue, where the device has a photo library to rescue from.
    public init(services: LibraryServices, navigator: AppNavigator = AppNavigator(), rescue: RescueController? = nil) {
        self.services = services
        self.navigator = navigator
        self.rescue = rescue
    }

    public var body: some View {
        NavigationSplitView {
            sidebar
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
        .sheet(item: Binding(get: { rowSheets.addToGroup }, set: { rowSheets.addToGroup = $0 })) { link in
            AddToGroupSheet(itemIDs: [link.id], services: services)
        }
        .sheet(item: Binding(get: { rowSheets.addAction }, set: { rowSheets.addAction = $0 })) { link in
            NewActionSheet(itemID: link.id, groupID: nil, services: services)
        }
        .onChange(of: selection) {
            path = NavigationPath()
        }
        .sheet(isPresented: Binding(get: { !onboarded }, set: { if !$0 { onboarded = true } })) {
            OnboardingView(rescue: rescue) { startedRescue in
                onboarded = true
                if startedRescue { selection = .screenshots }
            }
            .interactiveDismissDisabled()
        }
        // Menu commands reach the window in front through its focused value; one sent
        // while no window had focus (the Mac's menu bar, a window just reopened) waits
        // here for the window that is.
        .focusedSceneValue(\.libraryActions, LibraryActions(perform: perform))
        .onChange(of: navigator.command, initial: true) { takeCommand() }
        .onChange(of: isKeyWindow) {
            takeCommand()
            takeDestination()
        }
        #if os(iOS)
        .background(KeyWindowReader(isKey: $isKeyWindow))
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
        .recentChangeBanner(items: services.items)
        .editFailureAlert()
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
    /// Whether this window takes what the app as a whole was asked: the key window, or
    /// the only one. The Mac has one library window.
    private var takesAppRequests: Bool {
        #if os(iOS)
        isKeyWindow || UIApplication.shared.connectedScenes.count <= 1
        #else
        true
        #endif
    }

    private func takeCommand() {
        guard takesAppRequests, let command = navigator.command else { return }
        navigator.command = nil
        perform(command)
    }

    private func takeDestination() {
        guard takesAppRequests, let destination = navigator.destination else { return }
        navigator.destination = nil
        open(destination)
    }

    /// A menu command, in this window.
    private func perform(_ command: AppNavigator.Command) {
        switch command {
        case .newNote: showsNewNote = true
        case .newGroup: showsNewGroup = true
        case .search:
            // Already on Search with an item open: back to Search itself.
            path = NavigationPath()
            selection = .search
        }
    }

    /// Follows a notification tap (PRD M1, M2).
    private func open(_ destination: MomentDestination) {
        switch destination {
        case .item(let id):
            if selection == nil {
                // On iPhone the detail column isn't showing while the sidebar is. Choosing
                // the Inbox resets the path, so the item goes on after that has happened.
                selection = .inbox
                Task { @MainActor in path.append(ItemLink(id: id)) }
            } else {
                path.append(ItemLink(id: id))
            }
        case .group(let id):
            path = NavigationPath()
            selection = .group(id)
        case .nextActions:
            path = NavigationPath()
            selection = .nextActions
        case .weeklyReview:
            path = NavigationPath()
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

/// What a window does with the library's menu commands: the window in front gets them.
struct LibraryActions {
    let perform: @MainActor (AppNavigator.Command) -> Void
}

extension FocusedValues {
    @Entry var libraryActions: LibraryActions? = nil
}

#if os(iOS)
/// Tells whether the window this view is in is the key window (the one taking input),
/// and when that changes.
private struct KeyWindowReader: UIViewRepresentable {
    @Binding var isKey: Bool

    func makeUIView(context: Context) -> KeyWindowView {
        let view = KeyWindowView()
        view.isUserInteractionEnabled = false
        view.onChange = { isKey = $0 }
        return view
    }

    func updateUIView(_ view: KeyWindowView, context: Context) {
        view.onChange = { isKey = $0 }
    }

    final class KeyWindowView: UIView {
        var onChange: ((Bool) -> Void)?
        private var observers: [any NSObjectProtocol] = []

        override func didMoveToWindow() {
            super.didMoveToWindow()
            for observer in observers { NotificationCenter.default.removeObserver(observer) }
            observers = []
            guard let window else { return }
            report()
            for name in [UIWindow.didBecomeKeyNotification, UIWindow.didResignKeyNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.report() }
                })
            }
        }

        /// After the current update: state can't change during one.
        private func report() {
            let (isKey, onChange) = (window?.isKeyWindow ?? false, onChange)
            Task { @MainActor in onChange?(isKey) }
        }
    }
}
#endif
