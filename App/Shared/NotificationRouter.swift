//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Foundation
import UserNotifications
#if os(iOS)
import UIKit
#endif
import Moments

/// Receives notification answers (Open, Done, Remind Me Tomorrow, Not Interested,
/// swiped away) and passes them on as `MomentResponse`s. Shows Moments as banners
/// while the app is in front, too.
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate, Sendable {
    /// With the identifier of the window the tap opened, where there are several (iPad).
    private let handle: @Sendable (MomentResponse, _ scene: String?) async -> Void

    init(handle: @escaping @Sendable (MomentResponse, _ scene: String?) async -> Void) {
        self.handle = handle
    }

    // The completion-handler forms, not the `async` ones: an `async` delegate method runs
    // on a background thread and its answer reaches UIKit from there, which ends the app
    // ("Call must be made on main thread") the moment a notification is tapped. Each
    // answer here is given on the main thread, once the tap has been carried out.

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions) -> Void
    ) {
        Task { @MainActor in completionHandler([.banner, .list, .sound]) }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        // The response isn't marked Sendable, but nothing changes it once handed over,
        // and it's read only on the main thread from here on.
        nonisolated(unsafe) let tapped = response
        let handle = self.handle
        Task { @MainActor in
            defer { completionHandler() }
            let content = tapped.notification.request.content
            guard let moment = MomentResponse(
                actionIdentifier: tapped.actionIdentifier,
                userInfo: content.userInfo,
                title: content.title,
                body: content.body
            ) else { return }
            #if os(iOS)
            // The window the tap opened: UIKit's, read here on the main thread.
            let scene = tapped.targetScene?.session.persistentIdentifier
            #else
            let scene: String? = nil
            #endif
            await handle(moment, scene)
        }
    }
}
