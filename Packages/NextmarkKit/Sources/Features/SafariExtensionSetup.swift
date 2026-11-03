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
import SafariServices
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif
import Capture

/// Laterwise's Safari extension: whether it's on, and Safari's settings to turn it on.
/// Safari installs it off; until it's on, and allowed on websites, text shared from
/// Safari comes without its page and highlights aren't drawn on their pages.
enum SafariExtension {
    static var identifier: String {
        (Bundle.main.bundleIdentifier ?? "com.veloworkspaces.nextmark") + ".safari"
    }

    /// On or off; nil where Safari can't say (iPhone and iPad before iOS 26.2), unless
    /// it has run here, which only an extension that's on does.
    static func isEnabled() async -> Bool? {
        #if os(macOS)
        if let enabled = try? await SFSafariExtensionManager.stateOfSafariExtension(withIdentifier: identifier).isEnabled {
            return enabled
        }
        #elseif os(iOS)
        if #available(iOS 26.2, *),
           let enabled = try? await SFSafariExtensionManager.stateOfExtension(withIdentifier: identifier).isEnabled {
            return enabled
        }
        #endif
        return SafariExtensionUse.hasBeenUsed() ? true : nil
    }

    /// Whether the system opens Safari's settings at Laterwise's extension.
    static var opensSettings: Bool {
        #if os(macOS)
        return true
        #else
        if #available(iOS 26.2, *) { return true }
        return false
        #endif
    }

    /// Safari's settings, at Laterwise's extension; false if they didn't open.
    @MainActor
    static func openSettings() async -> Bool {
        do {
            #if os(macOS)
            try await SFSafariApplication.showPreferencesForExtension(withIdentifier: identifier)
            return true
            #else
            guard #available(iOS 26.2, *) else { return false }
            try await SFSafariSettings.openExtensionsSettings(forIdentifiers: [identifier])
            return true
            #endif
        } catch {
            return false
        }
    }
}

/// How to turn on the extension, step by step, and whether it's on.
struct SafariExtensionSteps: View {
    let isEnabled: Bool?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text((index + 1).formatted())
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.tint)
                        .frame(minWidth: 16)
                        .accessibilityHidden(true)
                    Text(step)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if isEnabled == true {
                Label("Laterwise is on in Safari", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.subheadline.weight(.medium))
            }
        }
    }

    static var steps: [LocalizedStringKey] {
        #if os(macOS)
        [
            "Click Open Safari Settings, then select the checkbox next to Laterwise.",
            "Click Edit Websites, and set “When visiting other websites” to Allow.",
            "Then select text on a page and click the Laterwise button in Safari's toolbar, or Control-click and choose Save to Laterwise.",
        ]
        #else
        [
            SafariExtension.opensSettings
                ? "Tap Open Safari Settings, turn on Laterwise, and allow it on every website."
                : "Open the Settings app, go to Apps › Safari › Extensions › Laterwise, turn it on, and allow it on every website.",
            "Then select text in Safari, tap Share and choose Laterwise: it's saved with its page, and opens at its place.",
        ]
        #endif
    }
}

/// A button to Safari's settings at the extension, where the system has one.
struct OpenSafariSettingsButton: View {
    @State private var failed = false

    var body: some View {
        if SafariExtension.opensSettings {
            Button("Open Safari Settings", systemImage: "safari") {
                Task { failed = !(await SafariExtension.openSettings()) }
            }
            .alert("Safari Settings Didn't Open", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                #if os(macOS)
                Text("Open Safari, choose Safari › Settings, then click Extensions.")
                #else
                Text("Open the Settings app, then go to Apps › Safari › Extensions.")
                #endif
            }
        }
    }
}

extension View {
    /// Keeps `state` on whether the extension is on: read now and whenever Laterwise
    /// comes back to the front, as from Safari's settings.
    func readsSafariExtensionState(_ state: Binding<Bool?>) -> some View {
        modifier(SafariExtensionStateReader(state: state))
    }
}

private struct SafariExtensionStateReader: ViewModifier {
    @Binding var state: Bool?

    func body(content: Content) -> some View {
        content
            .task { state = await SafariExtension.isEnabled() }
            #if os(iOS)
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in refresh() }
            #elseif os(macOS)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
            #endif
    }

    private func refresh() {
        let state = $state
        Task { @MainActor in state.wrappedValue = await SafariExtension.isEnabled() }
    }
}

/// The steps in a sheet of their own, from Later's tip and from Settings.
struct SafariExtensionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isEnabled: Bool?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SafariExtensionSteps(isEnabled: isEnabled)
                        .padding(.vertical, 4)
                } footer: {
                    Text("Text you select in Safari is then saved with its page and opens at its place. With Pro, your highlights show on their pages, and a bar of colors appears under text you select.")
                }
                if isEnabled != true, SafariExtension.opensSettings {
                    Section {
                        OpenSafariSettingsButton()
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Laterwise in Safari")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(ButtonTitle.done) { dismiss() }
                }
            }
        }
        .readsSafariExtensionState($isEnabled)
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 360)
        #endif
    }
}

/// At the top of Later until the extension is on, or the tip is closed: most people
/// never find Safari's extension settings on their own. Later decides when it shows.
struct SafariExtensionTip: View {
    static let closedKey = "tips.safariExtension.closed"
    let showSteps: () -> Void
    let close: () -> Void

    var body: some View {
        let content = HStack(alignment: .top, spacing: 12) {
            Image(systemName: "safari")
                .font(.title2)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Turn On Laterwise in Safari")
                    .font(.headline)
                Text("Save pages with the words you select, and open them at their place.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Show Me How", action: showSteps)
                    .buttonStyle(.borderless)
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
            Button(action: close) {
                Label("Close", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help(Text("Close this tip. Settings shows how to turn on Laterwise in Safari."))
        }
        #if os(macOS)
        content
            .padding(12)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
            .padding(.bottom, 8)
        #else
        Section { content.padding(.vertical, 4) }
        #endif
    }
}

/// Settings' row on the extension: on, or a button to the steps that turn it on.
public struct SafariExtensionSettingsRow: View {
    @State private var isEnabled: Bool?
    @State private var showsSteps = false

    public init() {}

    public var body: some View {
        LabeledContent {
            if isEnabled == true {
                // Plain words and a mark: a label as a row's value took a box of its own on iPhone.
                HStack(spacing: 6) {
                    Text("On")
                        .foregroundStyle(.secondary)
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .imageScale(.small)
                }
            } else {
                Button("Turn On…") { showsSteps = true }
                    .buttonStyle(.borderless)
            }
        } label: {
            Label("Laterwise in Safari", systemImage: "safari")
        }
        .readsSafariExtensionState($isEnabled)
        .sheet(isPresented: $showsSteps) { SafariExtensionSheet() }
    }
}
