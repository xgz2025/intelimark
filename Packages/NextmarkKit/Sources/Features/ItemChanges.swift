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

/// The last time items were marked done, trashed or brought back, so it can be
/// undone from a banner at the bottom of the window (or ⌘Z) for a few seconds.
@MainActor
@Observable
final class RecentChange {
    static let shared = RecentChange()

    struct Change: Identifiable {
        let id = UUID()
        let status: ItemStatus
        /// What each item was before, to put it back.
        let previous: [String: ItemStatus]
        let title: String?
        /// Laterwise did it (shows and trips that ended), not the person.
        var isAutomatic = false
    }

    private(set) var change: Change?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    static let visibleFor: Duration = .seconds(6)

    func record(_ change: Change) {
        self.change = change
        expiry?.cancel()
        expiry = Task { [weak self] in
            try? await Task.sleep(for: Self.visibleFor)
            guard !Task.isCancelled else { return }
            self?.clear(change.id)
        }
    }

    func clear(_ id: UUID? = nil) {
        guard id == nil || change?.id == id else { return }
        change = nil
    }

    /// Puts every item back where it was.
    func undo(using items: ItemRepository) {
        guard let change else { return }
        clear()
        let byStatus = Dictionary(grouping: change.previous.keys) { change.previous[$0] ?? .active }
        performEdit {
            for (status, ids) in byStatus {
                try await items.setStatus(status, forItems: ids)
            }
        }
    }
}

/// Shows and trips that ended were moved to Done (`finishPastShowsAndTrips`): says so,
/// with Undo.
@MainActor
public func announceFinishedShowsAndTrips(_ previous: [String: ItemStatus]) {
    guard !previous.isEmpty else { return }
    RecentChange.shared.record(.init(status: .done, previous: previous, title: nil, isAutomatic: true))
}

/// Marks items done, trashes them or brings them back, and offers Undo.
@MainActor
func changeStatus(_ status: ItemStatus, of items: [ItemRecord], using repository: ItemRepository) {
    let changing = items.filter { $0.status != status }
    guard !changing.isEmpty else { return }
    let previous = Dictionary(changing.map { ($0.id, $0.status) }, uniquingKeysWith: { first, _ in first })
    let ids = changing.map(\.id)
    performEdit {
        try await repository.setStatus(status, forItems: ids)
        RecentChange.shared.record(.init(
            status: status, previous: previous, title: changing.count == 1 ? changing[0].displayTitle : nil
        ))
    }
}

extension View {
    /// The Undo banner for `RecentChange`. Attach once, at the root.
    func recentChangeBanner(items: ItemRepository) -> some View {
        overlay(alignment: .bottom) {
            RecentChangeBanner(items: items)
        }
    }
}

private struct RecentChangeBanner: View {
    let items: ItemRepository
    private var recent: RecentChange { RecentChange.shared }

    var body: some View {
        if let change = recent.change {
            HStack(spacing: 12) {
                Image(systemName: Self.symbol(for: change.status))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Self.message(for: change)
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("Undo") { recent.undo(using: items) }
                    .keyboardShortcut("z", modifiers: .command)
                    .bold()
                Button {
                    recent.clear()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Close"))
                .help(Text("Close"))
            }
            .font(.callout)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: 520)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(change.id)
            .accessibilityElement(children: .contain)
        }
    }

    static func symbol(for status: ItemStatus) -> String {
        switch status {
        case .done: "checkmark.circle"
        case .trashed: "trash"
        default: "tray"
        }
    }

    static func message(for change: RecentChange.Change) -> Text {
        let count = change.previous.count
        if change.isAutomatic {
            return count == 1
                ? Text("A show or trip that's over moved to Done.")
                : Text("\(count) shows and trips that are over moved to Done.")
        }
        switch (change.status, change.title) {
        case (.done, let title?): return Text("Marked “\(title)” as done. Find it in Done.")
        case (.done, nil): return Text("Marked \(count) items as done. Find them in Done.")
        case (.trashed, let title?): return Text("Moved “\(title)” to the Trash.")
        case (.trashed, nil): return Text("Moved \(count) items to the Trash.")
        case (_, let title?): return Text("Moved “\(title)” back to Later.")
        case (_, nil): return Text("Moved \(count) items back to Later.")
        }
    }
}

/// Saves that were already in the library, saved again (`AlreadySaved`): said once,
/// at the top of the window, with the way to the one already there.
@MainActor
@Observable
public final class AlreadySavedNotice {
    public static let shared = AlreadySavedNotice()

    private(set) var notice: AlreadySaved?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    static let visibleFor: Duration = .seconds(8)

    public func announce(_ saved: [AlreadySaved]) {
        guard let last = saved.last else { return }
        notice = last
        expiry?.cancel()
        expiry = Task { [weak self] in
            try? await Task.sleep(for: Self.visibleFor)
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }

    func clear() {
        notice = nil
    }
}

extension View {
    /// The "Already in Laterwise" banner, also telling of a highlight added to its page,
    /// or kept apart at Free's limit (with Pro offered). Attach once, at the root.
    func alreadySavedBanner(open: @escaping (String) -> Void, offerPro: @escaping (ProFeature) -> Void) -> some View {
        overlay(alignment: .top) {
            AlreadySavedBanner(open: open, offerPro: offerPro)
        }
    }
}

private struct AlreadySavedBanner: View {
    let open: (String) -> Void
    let offerPro: (ProFeature) -> Void
    private var notice: AlreadySavedNotice { AlreadySavedNotice.shared }

    var body: some View {
        if let saved = notice.notice {
            HStack(spacing: 12) {
                Image(systemName: Self.symbol(saved.kind))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Self.title(saved.kind)
                        .font(.callout.weight(.semibold))
                    Self.detail(saved)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
                Spacer(minLength: 8)
                if saved.kind == .highlightLimit {
                    Button("Upgrade to Pro") {
                        notice.clear()
                        offerPro(.highlights)
                    }
                    .bold()
                } else {
                    Button("Open") {
                        notice.clear()
                        open(saved.itemID)
                    }
                    .bold()
                }
                Button {
                    notice.clear()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Close"))
                .help(Text("Close"))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: 560)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
            .accessibilityElement(children: .contain)
        }
    }

    static func symbol(_ kind: AlreadySaved.Kind) -> String {
        switch kind {
        case .savedAgain, .product, .sameHighlight: "checkmark.seal"
        case .highlightAdded: "highlighter"
        case .highlightLimit: "sparkles"
        }
    }

    static func title(_ kind: AlreadySaved.Kind) -> Text {
        switch kind {
        case .savedAgain, .product, .sameHighlight: Text("Already in Laterwise")
        case .highlightAdded: Text("Highlight Added")
        case .highlightLimit: Text("Saved on Its Own")
        }
    }

    static func detail(_ saved: AlreadySaved) -> Text {
        let day = saved.savedAt.formatted(date: .abbreviated, time: .omitted)
        switch saved.kind {
        case .savedAgain: return Text("“\(saved.title)”, saved \(day). It's back in Later.")
        case .product: return Text("“\(saved.title)”, saved \(day). Its price is being checked again.")
        case .sameHighlight: return Text("“\(saved.title)” has this highlight already. It's back in Later.")
        case .highlightAdded(let count): return Text("Added to “\(saved.title)”, now with \(count) highlights, at the top of Later.")
        case .highlightLimit:
            return Text("Its page has \(HighlightRecord.freeLimitPerPage) highlights, as many as Free keeps together. Pro keeps them all in one item.")
        }
    }
}
