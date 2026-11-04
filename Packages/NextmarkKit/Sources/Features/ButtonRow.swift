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

/// Buttons side by side while they fit at their own size, else one under another: a
/// language's longer words, or a larger text size, never squeeze or cut a label
/// ("Open Page", "View File" and "Share" in German don't fit an iPhone's width).
/// `ViewThatFits` chooses, so the row is measured and laid out the same way; buttons
/// that present something (a share sheet) present it from outside the row.
struct ButtonRow<Content: View>: View {
    var spacing: CGFloat = 10
    /// Where the buttons sit when stacked.
    var alignment: HorizontalAlignment = .leading
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: spacing) { content }
            VStack(alignment: alignment, spacing: spacing) { content }
        }
        // Icon and title both: left to itself, a button's label may drop its icon.
        .labelStyle(.titleAndIcon)
    }
}

extension View {
    /// A bordered button, filled when it's the one to tap.
    @ViewBuilder
    func borderedButton(prominent: Bool) -> some View {
        if prominent {
            buttonStyle(.borderedProminent)
        } else {
            buttonStyle(.bordered)
        }
    }
}
