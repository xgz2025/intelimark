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
struct ButtonRow: Layout {
    var spacing: CGFloat = 10
    /// Where the buttons sit when stacked.
    var alignment: HorizontalAlignment = .leading

    private func rowWidth(_ subviews: Subviews) -> CGFloat {
        subviews.map { $0.sizeThatFits(.unspecified).width }.reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0))
    }

    private func fitsInRow(_ subviews: Subviews, width: CGFloat?) -> Bool {
        guard let width else { return true }
        return rowWidth(subviews) <= width
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        if fitsInRow(subviews, width: proposal.width) {
            let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
            return CGSize(width: rowWidth(subviews), height: height)
        }
        let width = proposal.width ?? 0
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
        let height = sizes.map(\.height).reduce(0, +) + spacing * CGFloat(subviews.count - 1)
        return CGSize(width: min(width, sizes.map(\.width).max() ?? 0), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if fitsInRow(subviews, width: bounds.width) {
            var x = bounds.minX
            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            return
        }
        var y = bounds.minY
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            let x = switch alignment {
            case .center: bounds.minX + (bounds.width - size.width) / 2
            case .trailing: bounds.maxX - size.width
            default: bounds.minX
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: bounds.width, height: size.height))
            y += size.height + spacing
        }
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
