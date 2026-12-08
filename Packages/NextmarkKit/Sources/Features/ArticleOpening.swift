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
import Network
import Observation
import SwiftUI

/// Where a saved article opens (Settings › Reading; Docs/release_1.1.0.md §5.13, O3): as
/// the page itself in Safari (the default), or in the Reader, from its copy. With no
/// connection it opens in the Reader either way.
enum ArticleOpening: String, CaseIterable, Identifiable {
    case reader, safari
    var id: Self { self }

    static let key = "openArticlesIn"
    static let standard = ArticleOpening.safari

    var title: LocalizedStringKey {
        switch self {
        case .reader: "Reader"
        case .safari: "Safari"
        }
    }

    /// Whether an article with a copy on this device opens in the Reader.
    @MainActor
    func opensInReader(hasCopy: Bool) -> Bool {
        hasCopy && (self == .reader || !ConnectionStatus.shared.isOnline)
    }
}

/// Whether the device is online now: an article opens from its copy when it isn't.
@MainActor
@Observable
final class ConnectionStatus {
    static let shared = ConnectionStatus()

    private(set) var isOnline = true
    @ObservationIgnored private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { @Sendable path in
            let online = path.status == .satisfied
            Task { @MainActor in ConnectionStatus.shared.update(online) }
        }
        monitor.start(queue: DispatchQueue(label: "com.veloworkspaces.nextmark.connection"))
    }

    private func update(_ online: Bool) {
        if isOnline != online { isOnline = online }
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
