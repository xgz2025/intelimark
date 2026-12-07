//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import StoreKit
import SwiftUI
import Store

/// "Redeem Code": Apple's sheet for an offer code (a press or reviewer's one-time code, a
/// campaign's custom code). What it unlocks arrives as a transaction; Pro is read again
/// when the sheet closes, so it shows unlocked at once.
///
/// Shown only once there are codes to redeem (`isOffered`): StoreKit can't say whether
/// any are set up in App Store Connect, and with none the sheet can only say so. Until
/// then a code still works from its redemption link or the App Store's own Redeem, and
/// arrives the same way (`Transaction.updates`).
struct RedeemCodeButton: View {
    /// Turn on in the release that follows the first offer codes made in App Store Connect.
    static let isOffered = false

    @Environment(ProAccess.self) private var pro: ProAccess?
    @State private var isRedeeming = false

    var body: some View {
        if Self.isOffered {
            Button("Redeem Code") { isRedeeming = true }
                .offerCodeRedemption(isPresented: $isRedeeming) { _ in
                    Task { await pro?.refresh() }
                }
        }
    }
}
