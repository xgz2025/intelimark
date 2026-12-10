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
import Features

@main
struct NextmarkApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var appDelegate
    #endif
    @State private var model: AppModel
    @State private var startupErrorSeen = false
    @Environment(\.scenePhase) private var scenePhase

    static let mainWindowID = "main"

    init() {
        let model = AppModel.live()
        _model = State(initialValue: model)
        // From launch, not from a window: on the Mac, captures from the menu bar, hotkey
        // and Services arrive with no window open. Not while hosting tests: an unsigned
        // test build has no iCloud entitlement, and the tests need none of it.
        if !AppModel.isHostingTests {
            #if os(iOS)
            // Saved articles' copies brought up to date in the background (§5.13, O5).
            CopyUpdateTask.register(model: model)
            #endif
            Task { await model.start() }
        }
    }

    var body: some Scene {
        #if os(macOS)
        // One main window: "Open Laterwise" brings it back instead of adding another.
        Window("Laterwise", id: Self.mainWindowID) {
            main.opensLibraryWindow(for: model)
        }
        .commands { MacLibraryCommands(navigator: model.navigator) }
        #else
        WindowGroup(id: Self.mainWindowID) { main }
            .commands { LibraryCommands(navigator: model.navigator) }
        #endif
        #if os(macOS)
        // The Reader's windows, one per article: resized, zoomed or full screen like any
        // window, and opened again where they were after a relaunch.
        WindowGroup("Reader", id: ReaderWindowRequest.windowID, for: ReaderWindowRequest.self) { $request in
            if let request {
                ReaderWindow(request: request, services: model.services)
                    .environment(model.pro)
            }
        }
        .defaultSize(width: 860, height: 1000)
        .windowToolbarStyle(.unified(showsTitle: true))
        MenuBarExtra("Laterwise", systemImage: "bookmark.fill") {
            QuickCaptureMenu()
        }
        Settings {
            MacSettingsView(onChange: model.services.refresh, onSyncNow: model.services.syncNow)
                .environment(model.pro)
        }
        #endif
    }

    private var main: some View {
        RootView(services: model.services, navigator: model.navigator, rescue: model.rescue)
            .environment(model.pro)
            // A widget's tap (`WidgetLink`).
            .onOpenURL { url in model.open(url) }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task { await model.becameActive() }
                }
            }
            .alert(
                "Laterwise Couldn't Open Your Library",
                isPresented: Binding(get: { model.startupError != nil && !startupErrorSeen }, set: { _ in startupErrorSeen = true })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Nothing has been lost: new saves wait safely until the library opens. Quit and reopen Laterwise, and if this keeps happening, contact support. (\(model.startupError ?? ""))")
            }
    }
}
