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

    public init(date: Binding<Date?>, isAllowed: Bool = true, onLocked: @escaping () -> Void = {}) {
        _date = date
        self.isAllowed = isAllowed
        self.onLocked = onLocked
    }

    public var body: some View {
        let now = Date()
        VStack(alignment: .leading, spacing: 10) {
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(ReadReminder.Preset.allCases) { choice in
                    if let time = choice.date(after: now) {
                        chip(Self.title(for: choice), systemImage: Self.symbol(for: choice), isSelected: preset == choice && !isCustom) {
                            if preset == choice && !isCustom {
                                clear()
                            } else {
                                preset = choice
                                isCustom = false
                                date = time
                            }
                        }
                    }
                }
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

    private func clear() {
        preset = nil
        isCustom = false
        date = nil
    }

    private func chip(_ title: LocalizedStringKey, systemImage: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            if isAllowed || isSelected { action() } else { onLocked() }
        } label: {
            Label(title, systemImage: systemImage)
                .font(.callout)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.12), in: Capsule())
                .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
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
