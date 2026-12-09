//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Foundation
import Model
import Network
import Observation
import SwiftUI

/// Where a saved article opens (Settings › Reading; Docs/release_1.1.0.md §5.13, O3): in
/// the Reader, from its copy (the default), or as the page itself in Safari. With no
/// connection it opens in the Reader either way; online, a copy that looks short (or was
/// made an older way) gives way to the page while it's made again.
enum ArticleOpening: String, CaseIterable, Identifiable {
    case reader, safari
    var id: Self { self }

    static let key = "openArticlesIn"
    static let standard = ArticleOpening.reader

    var title: LocalizedStringKey {
        switch self {
        case .reader: "Reader"
        case .safari: "Safari"
        }
    }

    /// Whether an article with `copy` on this device opens in the Reader: offline, any
    /// copy; online, a whole one, where the Reader is chosen.
    @MainActor
    func opensInReader(copy: ReadingCopy?) -> Bool {
        guard let copy else { return false }
        return !ConnectionStatus.shared.isOnline || (self == .reader && copy.isComplete)
    }
}

/// Whether the device is online now: an article opens from its copy when it isn't.
@MainActor
@Observable
final class ConnectionStatus {
    static let shared = ConnectionStatus()

    private(set) var isOnline = true
    /// On cellular or a personal hotspot.
    private(set) var isExpensive = false
    @ObservationIgnored private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { @Sendable path in
            let (online, expensive) = (path.status == .satisfied, path.isExpensive)
            Task { @MainActor in ConnectionStatus.shared.update(online, expensive: expensive) }
        }
        monitor.start(queue: DispatchQueue(label: "com.veloworkspaces.nextmark.connection"))
    }

    private func update(_ online: Bool, expensive: Bool) {
        if isOnline != online { isOnline = online }
        if isExpensive != expensive { isExpensive = expensive }
    }

    /// Whether a copy may be downloaded now, as Download on Cellular says.
    var allowsCopyDownloads: Bool {
        isOnline && (!isExpensive || ReadingCopySettings.downloadsOnCellular())
    }
}

/// How often saved articles' copies are brought up to date (Settings › Reading › Update
/// Saved Copies; Pro; Docs/release_1.1.0.md §5.13, O5). Monthly by default; never Daily.
public enum CopyUpdates: String, CaseIterable, Identifiable, Sendable {
    case weekly, monthly, never
    public var id: Self { self }

    public static let key = "updateSavedCopies"

    var title: LocalizedStringKey {
        switch self {
        case .weekly: "Weekly"
        case .monthly: "Monthly"
        case .never: "Never"
        }
    }

    var interval: TimeInterval? {
        switch self {
        case .weekly: 7 * 86_400
        case .monthly: 30 * 86_400
        case .never: nil
        }
    }
}

/// The reading copies' settings, for the app to act on (§5.13, O5 and O7).
public enum ReadingCopySettings {
    /// Download on Cellular: copies made on cellular too (on by default: an article saved
    /// on the way is there to read offline later).
    public static let cellularKey = "copiesOnCellular"
    /// When Remove Offline Copies was last used: older articles aren't copied again by
    /// themselves.
    public static let removedAtKey = "copiesRemovedAt"

    /// How long a copy goes before the site is asked whether its article changed; nil
    /// for never (without Pro, or set to Never).
    public static func updateInterval(isPro: Bool, defaults: UserDefaults = .standard) -> TimeInterval? {
        guard isPro else { return nil }
        let chosen = defaults.string(forKey: CopyUpdates.key).flatMap(CopyUpdates.init(rawValue:)) ?? .monthly
        return chosen.interval
    }

    public static func downloadsOnCellular(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: cellularKey) as? Bool ?? true
    }

    public static func removedAt(_ defaults: UserDefaults = .standard) -> Date {
        defaults.object(forKey: removedAtKey) as? Date ?? .distantPast
    }
}
