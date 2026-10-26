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

/// One-tap "Why are you saving this?" chips (PRD C1). Tapping the selected chip clears it.
public struct IntentPicker: View {
    @Binding private var selection: Intent?

    public init(selection: Binding<Intent?>) {
        _selection = selection
    }

    public var body: some View {
        // Every choice in sight: the chips wrap onto as many rows as the width needs,
        // rather than scrolling sideways past the edge.
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(Intent.allCases) { intent in
                IntentChip(intent: intent, isSelected: selection == intent) {
                    selection = selection == intent ? nil : intent
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// Lays its views out in rows as wide as it's given, starting a new row where the
/// next one wouldn't fit, as lines of words wrap.
public struct FlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    public init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(of: subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        let widest = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width.map { $0.isFinite ? $0 : widest } ?? widest, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(of: subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2), anchor: .topLeading, proposal: ProposedViewSize(size)
                )
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(of subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if !row.indices.isEmpty, needed > width {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

public struct IntentChip: View {
    let intent: Intent
    let isSelected: Bool
    let action: () -> Void

    public init(intent: Intent, isSelected: Bool, action: @escaping () -> Void) {
        self.intent = intent
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            // Its own symbol and words, not a Label: a list sizes a label's icon its own
            // way, so the chips' icons differed between an item and the Save sheet.
            HStack(spacing: 6) {
                Image(systemName: intent.symbolName)
                    .imageScale(.medium)
                    .accessibilityHidden(true)
                Text(intent.title)
            }
            .font(.callout)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(isSelected ? intent.tint.opacity(0.22) : Color.secondary.opacity(0.12), in: Capsule())
            .foregroundStyle(isSelected ? intent.tint : Color.primary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
