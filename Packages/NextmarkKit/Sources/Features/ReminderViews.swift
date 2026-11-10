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
import Library
import Store
import DesignSystem

extension ReminderTime {
    /// "2 hours before", "The evening before, 18:00".
    var title: String {
        switch self {
        case .before(let minutes):
            if minutes % (24 * 60) == 0 {
                let days = minutes / (24 * 60)
                return days == 1 ? String(localized: "1 day before") : String(localized: "\(days) days before")
            }
            if minutes % 60 == 0 {
                let hours = minutes / 60
                return hours == 1 ? String(localized: "1 hour before") : String(localized: "\(hours) hours before")
            }
            return String(localized: "\(minutes) minutes before")
        case .dayBefore(let hour):
            let time = (Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()) ?? Date())
                .formatted(date: .omitted, time: .shortened)
            return hour >= 17 ? String(localized: "The evening before, \(time)") : String(localized: "The day before, \(time)")
        }
    }
}

extension ReminderKind {
    var title: LocalizedStringKey {
        switch self {
        case .show: "Shows"
        case .flight: "Flights"
        case .train: "Trains, Buses and Boats"
        }
    }

    var symbolName: String {
        switch self {
        case .show: "ticket"
        case .flight: "airplane"
        case .train: "train.side.front.car"
        }
    }

    /// "The evening before, 18:00 · 2 hours before", or "None".
    static func summary(_ times: [ReminderTime]) -> String {
        times.isEmpty ? String(localized: "None") : times.map(\.title).joined(separator: " · ")
    }
}

/// Checkmarks for the reminder times a kind offers.
struct ReminderTimesMenu<MenuLabel: View>: View {
    let kind: ReminderKind
    @Binding var selection: [ReminderTime]
    @ViewBuilder let label: () -> MenuLabel

    var body: some View {
        Menu {
            ForEach(kind.options) { time in
                Toggle(time.title, isOn: Binding(
                    get: { selection.contains(time) },
                    set: { isOn in
                        if isOn {
                            selection.append(time)
                        } else {
                            selection.removeAll { $0 == time }
                        }
                    }
                ))
            }
        } label: {
            label()
        }
    }
}

/// A kind of reminder and its times. On the Mac, the times on the row's trailing edge,
/// as a pop-up; on iPhone and iPad, a settings row (the title on the left, one time to a
/// line on the right) that opens the times to choose from.
struct ReminderTimesRow: View {
    let title: LocalizedStringKey
    let symbolName: String
    let kind: ReminderKind
    @Binding var selection: [ReminderTime]

    var body: some View {
        #if os(macOS)
        LabeledContent {
            ReminderTimesMenu(kind: kind, selection: $selection) {
                Text(ReminderKind.summary(selection))
            }
            .fixedSize()
        } label: {
            Label(title, systemImage: symbolName)
        }
        #else
        // A settings row as iOS draws one: the title on the left, each time turned on a
        // line of its own on the right; tapped, the times to choose from, checked.
        NavigationLink {
            ReminderTimesPicker(title: title, kind: kind, selection: $selection)
        } label: {
            LabeledContent {
                times(alignment: .trailing)
            } label: {
                Label(title, systemImage: symbolName)
            }
        }
        #endif
    }
}

#if os(iOS)
extension ReminderTimesRow {
    /// The times turned on, one a line, in the menu's order whichever order they were
    /// turned on in.
    private func times(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            if selection.isEmpty {
                Text("None")
            } else {
                ForEach(kind.options.filter(selection.contains), id: \.self) { time in
                    Text(time.title)
                }
            }
        }
        .foregroundStyle(.secondary)
        .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
    }
}
#endif

#if os(iOS)
/// A kind's reminder times to turn on and off, each a row checked when it's on, as
/// Settings' choices are.
struct ReminderTimesPicker: View {
    let title: LocalizedStringKey
    let kind: ReminderKind
    @Binding var selection: [ReminderTime]

    var body: some View {
        Form {
            Section {
                ForEach(kind.options) { time in
                    Button {
                        if selection.contains(time) {
                            selection.removeAll { $0 == time }
                        } else {
                            selection.append(time)
                        }
                    } label: {
                        HStack {
                            Text(time.title)
                                .foregroundStyle(.primary)
                            Spacer()
                            if selection.contains(time) {
                                Image(systemName: "checkmark")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.tint)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .accessibilityAddTraits(selection.contains(time) ? .isSelected : [])
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif

/// Settings: the default reminders for shows, flights, and trains, buses and boats.
struct ReminderDefaultsSection: View {
    @AppStorage(ReminderDefaults.enabledKey) private var isEnabled = true
    @State private var times: [ReminderKind: [ReminderTime]] = Dictionary(
        uniqueKeysWithValues: ReminderKind.allCases.map { ($0, ReminderDefaults.times(for: $0)) }
    )
    let onChange: @Sendable () async -> Void

    var body: some View {
        Section {
            Toggle("Remind Me Before Shows and Trips", isOn: $isEnabled)
            if isEnabled {
                ForEach(ReminderKind.allCases, id: \.self) { kind in
                    ReminderTimesRow(title: kind.title, symbolName: kind.symbolName, kind: kind, selection: binding(for: kind))
                }
            }
        } header: {
            Text("Shows and Trips")
        } footer: {
            Text("Free for every ticket and trip you save. You can change them on each one. They keep their time, even in quiet hours.")
        }
        .onChange(of: isEnabled) { reschedule() }
    }

    private func binding(for kind: ReminderKind) -> Binding<[ReminderTime]> {
        Binding(
            get: { times[kind] ?? [] },
            set: { newValue in
                times[kind] = newValue
                ReminderDefaults.set(newValue, for: kind)
                reschedule()
            }
        )
    }

    private func reschedule() {
        let onChange = onChange
        Task { await onChange() }
    }
}

/// An item's own reminders: its kind's defaults until changed here.
struct ItemRemindersSection: View {
    let item: ItemRecord
    let services: LibraryServices
    @AppStorage(ReminderDefaults.enabledKey) private var isEnabled = true

    private var kind: ReminderKind {
        guard item.saveType == .travel else { return .show }
        switch item.typedFields?.trip?.mode {
        case .train, .bus, .boat: return .train
        default: return .flight
        }
    }

    private var current: [ReminderTime] {
        item.reminders ?? ReminderDefaults.times(for: kind)
    }

    var body: some View {
        Section {
            if isEnabled {
                // Each reminder on a row of its own, with when it rings; swiped away to drop it.
                let times = kind.options.filter(current.contains)
                if times.isEmpty {
                    Text("No reminders")
                        .foregroundStyle(.secondary)
                }
                ForEach(times, id: \.self) { time in
                    HStack(spacing: 12) {
                        Image(systemName: "bell.fill")
                            .foregroundStyle(.tint)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(time.title)
                            if let rings = ringDate(time) {
                                Text(rings.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().hour().minute()))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    let dropped = Set(offsets.map { times[$0] })
                    save(current.filter { !dropped.contains($0) })
                }
                ReminderTimesMenu(kind: kind, selection: Binding(get: { current }, set: { save($0) })) {
                    Label("Change Reminders", systemImage: "slider.horizontal.3")
                }
                if item.reminders != nil {
                    Button("Use My Usual Reminders") { save(nil) }
                }
            } else {
                Text("Reminders for shows and trips are off in Settings.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Reminders")
        }
    }

    /// When a reminder rings for the next showing or departure still to come, where its
    /// time is known: a trip's next setting off, not a connection (`TripFields.beginsStretch`).
    private func ringDate(_ time: ReminderTime, now: Date = Date()) -> Date? {
        let trip = item.saveType == .travel ? item.typedFields?.trip : nil
        let anchors = item.saveType == .show ? item.showStart.map { [$0] } ?? [] : item.departures
        guard let anchor = anchors.first(where: { $0.date > now && trip?.beginsStretch(at: $0.date) != false }), anchor.hasTime
        else { return nil }
        let rings: Date? = switch time {
        case .before(let minutes): anchor.date.addingTimeInterval(-Double(minutes) * 60)
        case .dayBefore(let hour):
            Calendar.current.date(byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: anchor.date))
                .flatMap { Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: $0) }
        }
        return rings.flatMap { $0 > now ? $0 : nil }
    }

    private func save(_ reminders: [ReminderTime]?) {
        let (items, id, refresh) = (services.items, item.id, services.refresh)
        let sorted = reminders.map { $0.sorted { lhs, rhs in kind.options.firstIndex(of: lhs) ?? 0 < kind.options.firstIndex(of: rhs) ?? 0 } }
        performEdit {
            try await items.setReminders(sorted, forItem: id)
            await refresh()
        }
    }
}

extension LibraryServices {
    /// Whether another reminder for a time may be set: always with Pro; on Free, while
    /// its one isn't taken (`ReadReminder.freeLimit`).
    func canAddReminder(isPro: Bool) async -> Bool {
        if isPro { return true }
        let count = (try? await actions.timedReminderCount()) ?? 0
        return count < ReadReminder.freeLimit
    }
}

/// "Remind Me to Read…": a time for the item, kept as an action that rings then.
struct ReadReminderSheet: View {
    let itemID: String
    let services: LibraryServices
    var title: String = ReadReminder.actionTitle
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ReadReminderPicker(date: $date)
                } footer: {
                    Text("A notification then opens it. The reminder is one of its actions: check it off when you've read it.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Remind Me to Read")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(date == nil)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 300)
        #endif
    }

    private func save() {
        guard let date else { return }
        let (actions, refresh, id, title) = (services.actions, services.refresh, itemID, title)
        performEdit {
            try await actions.remind(itemID: id, at: date, title: title)
            // A reminder was just asked for: the moment to ask to notify, if not yet asked.
            await NotificationAccess.request()
            await refresh()
        }
        dismiss()
    }
}

extension View {
    /// The reminder sheet and, where Free has no reminder left, the paywall.
    func readReminderSheets(
        itemID: String, title: String, services: LibraryServices, isPresented: Binding<Bool>, showsPaywall: Binding<Bool>
    ) -> some View {
        sheet(isPresented: isPresented) {
            ReadReminderSheet(itemID: itemID, services: services, title: title)
        }
        .sheet(isPresented: showsPaywall) {
            ProPaywallView(feature: .moments)
        }
    }
}
