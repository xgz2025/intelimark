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

/// "Remind me to read it": quick times as chips (this evening, tomorrow, the weekend,
/// next week) or a time of one's own. Tapping the chosen one clears it. Where Free
/// has no reminder left, a tap calls `onLocked` instead (the paywall, or a word).
public struct ReadReminderPicker: View {
    @Binding private var date: Date?
    private let isAllowed: Bool
    private let onLocked: () -> Void
    @State private var preset: ReadReminder.Preset?
    @State private var isCustom = false
    /// One width for every chip's symbol, so their words line up.
    @ScaledMetric(relativeTo: .callout) private var symbolWidth: CGFloat = 20

    public init(date: Binding<Date?>, isAllowed: Bool = true, onLocked: @escaping () -> Void = {}) {
        _date = date
        self.isAllowed = isAllowed
        self.onLocked = onLocked
    }

    public var body: some View {
        let now = Date()
        VStack(alignment: .leading, spacing: 10) {
            // Even columns, all in one font: three where every choice fits on a line, else
            // two, where a long one ("Tomorrow Morning", "Mañana por la mañana") takes two
            // lines and the others in its row grow to its height. Never one shrunk alone.
            let choices = Self.choices(after: now)
            ViewThatFits(in: .horizontal) {
                grid(of: choices, columns: 3, now: now)
                grid(of: choices, columns: 2, now: now)
            }
            if isCustom {
                DatePicker(
                    "Remind Me",
                    selection: Binding(get: { date ?? now.addingTimeInterval(3600) }, set: { date = $0 }),
                    in: now...,
                    displayedComponents: [.date, .hourAndMinute]
                )
            }
            if let date {
                Label {
                    Text("Reminds you \(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().hour().minute()))")
                } icon: {
                    Image(systemName: "bell.fill")
                }
                .labelStyle(.note)
                .font(.caption)
                .foregroundStyle(.tint)
            }
        }
        .padding(.vertical, 4)
        .onAppear {
            // Shown again with a time already chosen: that time, as one of its own.
            if date != nil, preset == nil { isCustom = true }
        }
    }

    /// A quick time, or one of one's own.
    private enum Choice: Hashable {
        case preset(ReadReminder.Preset)
        case custom
    }

    /// The quick times still ahead (not "This Evening" late at night), then Pick a Time.
    private static func choices(after now: Date) -> [Choice] {
        ReadReminder.Preset.allCases.filter { $0.date(after: now) != nil }.map(Choice.preset) + [.custom]
    }

    private func grid(of choices: [Choice], columns: Int, now: Date) -> some View {
        let rows = stride(from: 0, to: choices.count, by: columns).map { Array(choices[$0..<min($0 + columns, choices.count)]) }
        return Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { choice in
                        chip(for: choice, now: now)
                    }
                    // The last row's empty places, so its chips keep the columns' width.
                    ForEach(row.count..<columns, id: \.self) { _ in
                        Color.clear.gridCellUnsizedAxes(.vertical)
                    }
                }
            }
        }
        // Each row as tall as its tallest chip, the others filling it, and no taller.
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func chip(for choice: Choice, now: Date) -> some View {
        switch choice {
        case .preset(let preset):
            chip(Self.title(for: preset), systemImage: Self.symbol(for: preset), isSelected: self.preset == preset && !isCustom) {
                if self.preset == preset && !isCustom {
                    clear()
                } else if let time = preset.date(after: Date()) {
                    self.preset = preset
                    isCustom = false
                    date = time
                }
            }
        case .custom:
            chip("Pick a Time", systemImage: "calendar.badge.clock", isSelected: isCustom) {
                if isCustom {
                    clear()
                } else {
                    isCustom = true
                    preset = nil
                    date = date ?? ReadReminder.Preset.tomorrowEvening.date(after: now)
                }
            }
        }
    }

    private func clear() {
        preset = nil
        isCustom = false
        date = nil
    }

    private func chip(_ title: LocalizedStringKey, systemImage: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            if isAllowed || isSelected { action() } else { onLocked() }
        } label: {
            // Its own symbol and words, not a Label: a form sizes a label's icon its own
            // way (on iPad, large and different for each symbol).
            // Symbols in one column, words after them, all the same size: a long title
            // wraps to a second line rather than shrinking.
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: systemImage)
                    .imageScale(.medium)
                    .frame(width: symbolWidth)
                    .accessibilityHidden(true)
                Text(title)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.callout)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(isSelected ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.12), in: .rect(cornerRadius: 10, style: .continuous))
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
            .contentShape(.rect(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    static func title(for preset: ReadReminder.Preset) -> LocalizedStringKey {
        switch preset {
        case .thisEvening: "This Evening"
        case .tomorrowMorning: "Tomorrow Morning"
        case .tomorrowEvening: "Tomorrow Evening"
        case .thisWeekend: "This Weekend"
        case .nextWeek: "Next Week"
        }
    }

    static func symbol(for preset: ReadReminder.Preset) -> String {
        switch preset {
        case .thisEvening, .tomorrowEvening: "moon"
        case .tomorrowMorning: "sunrise"
        case .thisWeekend: "sun.max"
        case .nextWeek: "calendar"
        }
    }
}

/// A line's icon at the size of its words, just before them: a form on iPad otherwise
/// gives a label's icon a column of its own, and a large one.
public struct NoteLabelStyle: LabelStyle {
    public func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

extension LabelStyle where Self == NoteLabelStyle {
    public static var note: NoteLabelStyle { NoteLabelStyle() }
}
