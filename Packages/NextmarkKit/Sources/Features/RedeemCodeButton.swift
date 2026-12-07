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
struct RedeemCodeButton: View {
    @Environment(ProAccess.self) private var pro: ProAccess?
    @State private var isRedeeming = false

    var body: some View {
        Button("Redeem Code") { isRedeeming = true }
            .offerCodeRedemption(isPresented: $isRedeeming) { _ in
                Task { await pro?.refresh() }
            }
    }
}
