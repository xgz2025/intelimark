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

/// Where a saved article opens (Settings › Reading; Docs/release_1.1.0.md §5.13, O3): in
/// the Reader, from its copy (the default), or as the page itself in Safari. With no
/// connection it opens in the Reader either way.
enum ArticleOpening: String, CaseIterable, Identifiable {
    case reader, safari
    var id: Self { self }

    static let key = "openArticlesIn"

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
