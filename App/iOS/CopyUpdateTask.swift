//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import BackgroundTasks
import Foundation

/// Brings saved articles' copies up to date in the background on iPhone and iPad (Pro,
/// Update Saved Copies; Docs/release_1.1.0.md §5.13, O5): a processing task the system
/// runs while the device is charging and connected. On the Mac, the app's own loop does it.
enum CopyUpdateTask {
    static let identifier = "com.veloworkspaces.nextmark.copies"

    /// At launch, before the app has finished launching, as the system requires.
    @MainActor
    static func register(model: AppModel) {
        // The system calls this on its own queue.
        _ = BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { @Sendable task in
            let box = TaskBox(task: task)
            let work = Task { @MainActor in await model.updateCopiesInBackground() }
            // Before anything else: the system may end the task at any moment, and one with
            // no expiration handler then ends the app.
            task.expirationHandler = { work.cancel() }
            Task { @MainActor in
                await work.value
                box.task.setTaskCompleted(success: !work.isCancelled)
                schedule()
            }
        }
    }

    /// Asks for the next run: about twice a day at most; the system picks when.
    static func schedule() {
        let request = BGProcessingTaskRequest(identifier: identifier)
        request.requiresExternalPower = true
        request.requiresNetworkConnectivity = true
        request.earliestBeginDate = Date(timeIntervalSinceNow: 12 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}

/// The system's task, handed from its queue to the main actor.
private final class TaskBox: @unchecked Sendable {
    let task: BGTask

    init(task: BGTask) {
        self.task = task
    }
}
