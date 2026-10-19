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

/// The File and Edit menu commands (Mac, and an iPad's keyboard): New Note or Link
/// ⌘N, New Group ⇧⌘N, Find in Library ⌥⌘F (⌘F stays the system's Find, for text),
/// and the sidebar toggle.
public struct LibraryCommands: Commands {
    let navigator: AppNavigator
    /// The window in front: with several windows (iPad), only it acts.
    @FocusedValue(\.libraryWindow) private var window
    /// Brings the library window forward first (on the Mac it may be closed).
    let showLibrary: @MainActor () -> Void

    public init(navigator: AppNavigator, showLibrary: @escaping @MainActor () -> Void = {}) {
        self.navigator = navigator
        self.showLibrary = showLibrary
    }

    public var body: some Commands {
        SidebarCommands()
        CommandGroup(after: .newItem) {
            Button("New Note or Link…") { run(.newNote) }
                .keyboardShortcut("n")
            Button("New Group…") { run(.newGroup) }
                .keyboardShortcut("n", modifiers: [.command, .shift])
        }
        CommandGroup(after: .textEditing) {
            Button("Find in Library") { run(.search) }
                .keyboardShortcut("f", modifiers: [.command, .option])
        }
    }

    private func run(_ command: AppNavigator.Command) {
        // No library window in front: bring it back; it takes the command when it's there.
        if window == nil { showLibrary() }
        navigator.perform(command, in: window)
    }
}
