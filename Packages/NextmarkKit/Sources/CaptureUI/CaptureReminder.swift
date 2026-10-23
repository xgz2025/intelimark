//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

#if canImport(UserNotifications)
import Foundation
import UserNotifications

/// A reading reminder chosen in the share sheet, scheduled there and then: it rings
/// even if Laterwise isn't opened before its time. Once the app has the save, it
/// schedules the reminder's own notification, which replaces this one (both are
/// "moment." requests, which the app replaces as a whole).
public enum CaptureReminder {
    public static func schedule(at date: Date, itemID: String, title: String?) async {
        let center = UNUserNotificationCenter.current()
        guard date > Date(), await center.notificationSettings().authorizationStatus == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Read it")
        content.body = title ?? ""
        content.sound = .default
        content.categoryIdentifier = "moment.item"
        content.threadIdentifier = "actionDue"
        // As the app's Moments write it: opening it opens the save.
        content.userInfo = ["reason": "actionDue", "targetID": itemID, "targetKind": "item"]
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let request = UNNotificationRequest(
            identifier: "moment.actionDue.capture.\(itemID)", content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
        try? await center.add(request)
    }
}
#endif
