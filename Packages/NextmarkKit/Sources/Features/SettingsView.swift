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
#if os(macOS) && DEBUG
import AppKit
#endif
import Model
import Intelligence
import Library
import Moments
import Store
import StoreKit

public struct SettingsView: View {
    /// Called when a setting that affects scheduling or sync changes.
    private let onChange: @Sendable () async -> Void
    private let onSyncNow: @Sendable () async -> Void

    @AppStorage(MomentSettings.Key.enabled) private var momentsEnabled = true
    @AppStorage(ReminderDefaults.enabledKey) private var showAndTripReminders = true
    @AppStorage(MomentSettings.Key.maxPerDay) private var maxPerDay = 3
    @AppStorage(MomentSettings.Key.quietStart) private var quietStart = 22
    @AppStorage(MomentSettings.Key.quietEnd) private var quietEnd = 8
    @AppStorage(MomentSettings.Key.quietStartMinute) private var quietStartMinute = 0
    @AppStorage(MomentSettings.Key.quietEndMinute) private var quietEndMinute = 0
    @AppStorage(MomentSettings.Key.reviewEnabled) private var reviewEnabled = true
    @AppStorage(MomentSettings.Key.reviewWeekday) private var reviewWeekday = 1
    @AppStorage(MomentSettings.Key.reviewHour) private var reviewHour = 18
    @AppStorage(MomentSettings.Key.reviewMinute) private var reviewMinute = 0
    @AppStorage(SyncSettings.Key.enabled) private var syncEnabled = true
    @AppStorage(SyncSettings.Key.originals) private var syncOriginals = true
    @AppStorage(SyncSettings.Key.lastSyncedAt) private var lastSyncedAt: Double = 0
    @AppStorage(SyncSettings.Key.status) private var syncStatus = ""
    @AppStorage(SharedFrom.attributionKey) private var addsSharedFrom = true
    /// In the App Group: Laterwise's Safari extension reads it.
    @AppStorage(SavedHighlights.colorBarKey, store: UserDefaults(suiteName: AppGroup.identifier)) private var showsColorBar = true
    @AppStorage(OnboardingView.completedKey) private var onboarded = true
    @State private var isSyncing = false
    @State private var showsPaywall = false
    @State private var showsAcknowledgements = false
    @State private var showsManageSubscriptions = false
    @Environment(ProAccess.self) private var pro: ProAccess?
    @Environment(\.openURL) private var openURL

    /// False in the Mac Settings window, which has the capture settings in a tab of its own.
    let linksToMacSettings: Bool

    public init(
        onChange: @escaping @Sendable () async -> Void = {}, onSyncNow: @escaping @Sendable () async -> Void = {},
        linksToMacSettings: Bool = true
    ) {
        self.linksToMacSettings = linksToMacSettings
        self.onChange = onChange
        self.onSyncNow = onSyncNow
    }

    public var body: some View {
        Form {
            Section {
                if pro?.isPro == true {
                    LabeledContent("Laterwise Pro") {
                        if pro?.hasLifetime == true { Text("Lifetime") } else { Text("Active") }
                    }
                    if pro?.hasSubscription == true {
                        Button("Manage Subscription") { showsManageSubscriptions = true }
                    }
                } else {
                    Button("Upgrade to Pro", systemImage: "sparkles") { showsPaywall = true }
                    RestorePurchasesButton()
                }
            } header: {
                Text("Laterwise Pro")
            } footer: {
                if pro?.isPro != true {
                    Text("Pro adds Moments, Briefs, unlimited smart groups and all your highlights together, in color on the page. Saving, search, sync and the Weekly Review are always free.")
                } else if pro?.hasLifetime == true, pro?.hasSubscription == true {
                    Text("You own Pro for life, so you can cancel your subscription in Manage Subscription.")
                }
            }
            ReminderDefaultsSection(onChange: onChange)
            Section {
                if pro?.isPro != true {
                    ProUpsellRow(text: "Date reminders come with Pro", feature: .moments)
                }
                NotificationAccessRow(isNeeded: (momentsEnabled && pro?.isPro == true) || reviewEnabled || showAndTripReminders)
                // Off, not on-but-locked, until it's theirs to turn on.
                Toggle("Remind Me About Dates in My Saves", isOn: Binding(
                    get: { momentsEnabled && pro?.isPro == true },
                    set: { momentsEnabled = $0 }
                ))
                .disabled(pro?.isPro != true)
                if momentsEnabled && pro?.isPro == true {
                    Stepper("At most \(maxPerDay) a day", value: $maxPerDay, in: 1...6)
                    DatePicker("Quiet from", selection: time($quietStart, $quietStartMinute), displayedComponents: .hourAndMinute)
                    DatePicker("Quiet until", selection: time($quietEnd, $quietEndMinute), displayedComponents: .hourAndMinute)
                }
            } header: {
                Text("Moments")
            } footer: {
                Text("Events, deadlines, sale ends, plan dates and due actions come back as notifications. Types you keep dismissing are paused for a month.")
            }
            Section("Weekly Review") {
                Toggle("Remind Me to Review", isOn: $reviewEnabled)
                if reviewEnabled {
                    Picker("Day", selection: $reviewWeekday) {
                        ForEach(1...7, id: \.self) { weekday in
                            Text(Calendar.current.weekdaySymbols[weekday - 1]).tag(weekday)
                        }
                    }
                    DatePicker("Time", selection: time($reviewHour, $reviewMinute), displayedComponents: .hourAndMinute)
                }
            }
            Section {
                Toggle("Sync with iCloud", isOn: $syncEnabled)
                if syncEnabled {
                    Toggle("Sync Original Files", isOn: $syncOriginals)
                    if !syncStatus.isEmpty {
                        Label(syncStatus, systemImage: "exclamationmark.icloud")
                            .foregroundStyle(.secondary)
                    } else if lastSyncedAt > 0 {
                        LabeledContent("Last Synced") {
                            Text(Date(timeIntervalSinceReferenceDate: lastSyncedAt), format: .relative(presentation: .named))
                        }
                    }
                    Button("Sync Now", systemImage: "arrow.triangle.2.circlepath.icloud") {
                        let onSyncNow = onSyncNow
                        isSyncing = true
                        Task {
                            await onSyncNow()
                            isSyncing = false
                        }
                    }
                    .disabled(isSyncing)
                }
            } header: {
                Text("iCloud")
            } footer: {
                Text("Your library syncs through your private iCloud database; Laterwise has no server. The text of each save is end-to-end encrypted, and files are too with Advanced Data Protection. Without original files, titles, notes, text and previews still sync, using little iCloud space.")
            }
            Section {
                // One row: what it is, and whether it's on. Its status as plain words: a
                // label as a row's value took a box of its own on iPhone.
                let status = IntelligenceStatus.current
                LabeledContent {
                    HStack(spacing: 6) {
                        Text(status.description)
                            .foregroundStyle(.secondary)
                        Image(systemName: status.isAvailable ? "checkmark.circle.fill" : "minus.circle")
                            .foregroundStyle(status.isAvailable ? Color.green : Color.secondary)
                            .imageScale(.small)
                    }
                } label: {
                    Label("Apple Intelligence", systemImage: "apple.intelligence")
                }
            } footer: {
                Text(IntelligenceStatus.current.explanation)
            }
            #if os(iOS)
            // Safari shares selected text without its page: the extension notes the page.
            Section {
                SafariExtensionSettingsRow()
            } header: {
                Text("Highlights from Safari")
            } footer: {
                Text("Text you select in Safari and share to Laterwise is then saved with its page, and opens at its place. The extension notes only the last text you selected, on this device, for half an hour.")
            }
            #endif
            #if os(macOS)
            if linksToMacSettings {
                Section {
                    SettingsLink {
                        Label("Quick Capture, Services and Safari…", systemImage: "square.and.arrow.down")
                    }
                } footer: {
                    Text("Opens the Settings window, with the Mac's own capture settings.")
                }
            }
            #endif
            // Where articles open, their copies kept current, and the room they take (§5.13).
            ReadingSettingsSection()
            // Pro: highlights drawn on their pages in Safari, and the bar of colours.
            if pro?.isPro == true {
                Section {
                    Toggle("Show Colors When I Select Text", isOn: $showsColorBar)
                } header: {
                    Text("Highlights in Safari")
                } footer: {
                    Text("A bar of colors appears under text you select in Safari: tap one to save it as a highlight in that color. Your highlights show on their pages again either way.")
                }
            }
            Section {
                Toggle("Add “Saved with Laterwise”", isOn: $addsSharedFrom)
            } header: {
                Text("Sharing")
            } footer: {
                Text("A line after what you share in Messages, Mail or a chat app, with where to get Laterwise. Never on a link you copy or a file you AirDrop or save.")
            }
            #if DEBUG
            DebugSection()
            #endif
            Section("About") {
                LabeledContent("Version", value: NextmarkLinks.versionDescription)
                // In the library window: the welcome opens over it (not over the Mac's
                // Settings window).
                if linksToMacSettings {
                    Button("Show Welcome Again", systemImage: "hand.wave") { onboarded = false }
                }
                if let review = NextmarkLinks.writeReview {
                    Link(destination: review) {
                        Label("Rate Laterwise on the App Store", systemImage: "star")
                    }
                }
                Link(destination: NextmarkLinks.feedbackMail) {
                    Label("Send Feedback", systemImage: "envelope")
                }
                ShareLink(item: NextmarkLinks.appStore ?? NextmarkLinks.website) {
                    Label("Share Laterwise", systemImage: "square.and.arrow.up")
                }
                .aboutLinkStyle()
                Link(destination: NextmarkLinks.support) {
                    Label("Support", systemImage: "questionmark.circle")
                }
                Link(destination: NextmarkLinks.privacy) {
                    Label("Privacy Policy", systemImage: "hand.raised")
                }
                Button {
                    showsAcknowledgements = true
                } label: {
                    Label("Acknowledgements", systemImage: "doc.text")
                }
                .aboutLinkStyle()
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        .sheet(isPresented: $showsPaywall) {
            ProPaywallView()
        }
        .sheet(isPresented: $showsAcknowledgements) {
            AcknowledgementsView()
        }
        #if os(iOS)
        .manageSubscriptionsSheet(isPresented: $showsManageSubscriptions)
        #else
        .onChange(of: showsManageSubscriptions) {
            if showsManageSubscriptions {
                showsManageSubscriptions = false
                openURL(URL(string: "https://apps.apple.com/account/subscriptions")!)
            }
        }
        #endif
        .onChange(of: settingsFingerprint) {
            let onChange = onChange
            Task { await onChange() }
        }
    }

    /// A time of day, kept as its hour and minute.
    private func time(_ hour: Binding<Int>, _ minute: Binding<Int>) -> Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: hour.wrappedValue, minute: minute.wrappedValue, second: 0, of: Date()) ?? Date()
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            hour.wrappedValue = parts.hour ?? hour.wrappedValue
            minute.wrappedValue = parts.minute ?? minute.wrappedValue
        }
    }

    /// Changes whenever a scheduling setting does.
    private var settingsFingerprint: [Int] {
        [momentsEnabled ? 1 : 0, maxPerDay, quietStart, quietStartMinute, quietEnd, quietEndMinute, reviewEnabled ? 1 : 0, reviewWeekday,
         reviewHour, reviewMinute,
         syncEnabled ? 1 : 0, syncOriginals ? 1 : 0]
    }
}

#if DEBUG
/// Debug builds only, never in a release build: act as each plan without buying it.
private struct DebugSection: View {
    @AppStorage(DebugPlan.key) private var plan = DebugPlan.store
    @Environment(ProAccess.self) private var pro: ProAccess?

    var body: some View {
        Section {
            Picker(selection: $plan) {
                ForEach(DebugPlan.allCases, id: \.self) { plan in
                    Text(verbatim: Self.title(plan)).tag(plan)
                }
            } label: {
                Text(verbatim: "Act As")
            }
            Text(verbatim: "Now: " + (pro?.isPro == true ? "Pro" : "Free")
                + (pro?.hasLifetime == true ? ", lifetime" : "") + (pro?.hasSubscription == true ? ", subscription" : ""))
                .foregroundStyle(.secondary)
        } header: {
            Text(verbatim: "Debug")
        } footer: {
            Text(verbatim: "Debug builds only. \"StoreKit\" uses the real purchases (or the StoreKit configuration's).")
        }
        .onChange(of: plan) {
            Task { await pro?.refresh() }
        }
        #if os(macOS)
        DebugLanguageSection()
        #endif
    }

    static func title(_ plan: DebugPlan) -> String {
        switch plan {
        case .store: "StoreKit"
        case .free: "Free"
        case .monthly: "Pro Monthly"
        case .yearly: "Pro Yearly"
        case .lifetime: "Pro Lifetime"
        }
    }
}

#if os(macOS)
/// Debug builds only: the Mac app's own language, as iPhone offers in Settings › Apps ›
/// Laterwise, to check each language's dates and layout without changing the Mac's. It sets
/// this app's preferred language (`AppleLanguages`) and takes effect when the app relaunches;
/// the extensions keep the Mac's language.
private struct DebugLanguageSection: View {
    /// The app's languages, by their own names.
    struct Language: Hashable {
        let code: String
        let name: String
    }

    static let languages = [
        Language(code: "en", name: "English"), Language(code: "zh-Hans", name: "简体中文"),
        Language(code: "zh-Hant", name: "繁體中文"), Language(code: "ja", name: "日本語"),
        Language(code: "de", name: "Deutsch"), Language(code: "fr", name: "Français"),
        Language(code: "es", name: "Español"),
    ]
    static let key = "AppleLanguages"

    /// What the app was launched in: its own choice if one was set, else the Mac's.
    private static let launched = Self.chosen
    @State private var language = Self.chosen

    private static var chosen: String {
        guard let codes = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?[key] as? [String],
              let code = codes.first else { return "" }
        return code
    }

    var body: some View {
        Section {
            Picker(selection: $language) {
                Text(verbatim: "System").tag("")
                ForEach(Self.languages, id: \.code) { choice in
                    Text(verbatim: choice.name).tag(choice.code)
                }
            } label: {
                Text(verbatim: "App Language")
            }
            .onChange(of: language) { _, code in
                if code.isEmpty {
                    UserDefaults.standard.removeObject(forKey: Self.key)
                } else {
                    UserDefaults.standard.set([code], forKey: Self.key)
                }
            }
            if language != Self.launched {
                Button {
                    Self.relaunch()
                } label: {
                    Text(verbatim: "Relaunch Laterwise")
                }
            }
        } footer: {
            Text(verbatim: "Debug builds only. Takes effect when Laterwise relaunches. The Safari, Share and widget extensions keep the Mac's language.")
        }
    }

    /// Opens a new copy of the app, then quits this one.
    private static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            guard error == nil else { return }
            Task { @MainActor in NSApplication.shared.terminate(nil) }
        }
    }
}
#endif
#endif

private extension View {
    /// On the Mac, a button in About looks like the links beside it, not a push button.
    @ViewBuilder
    func aboutLinkStyle() -> some View {
        #if os(macOS)
        buttonStyle(.link)
        #else
        self
        #endif
    }
}
