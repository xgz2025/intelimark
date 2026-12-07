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

/// Schedules Moments as local notifications (Docs/architecture.md §8). Permission
/// is asked the first time there is something to schedule, never at launch.
public struct UserNotificationScheduler: MomentScheduling {
    static let momentPrefix = "moment."
    static let snoozePrefix = "snooze."

    public init() {}

    /// Notification actions: Done, Tomorrow, Not Interested (PRD M5 learns from the last).
    public static func registerCategories() {
        let done = UNNotificationAction(identifier: MomentResponse.Action.done.rawValue, title: String(localized: "Mark as Done"), options: [])
        let snooze = UNNotificationAction(identifier: MomentResponse.Action.snooze.rawValue, title: String(localized: "Remind Me Tomorrow"), options: [])
        let dismiss = UNNotificationAction(
            identifier: MomentResponse.Action.dismiss.rawValue, title: String(localized: "Not Interested"), options: [.destructive]
        )
        func category(_ kind: MomentCandidate.TargetKind, _ actions: [UNNotificationAction]) -> UNNotificationCategory {
            UNNotificationCategory(identifier: categoryID(kind), actions: actions, intentIdentifiers: [], options: [.customDismissAction])
        }
        UNUserNotificationCenter.current().setNotificationCategories([
            category(.item, [done, snooze, dismiss]),
            category(.action, [done, snooze]),
            category(.group, [snooze, dismiss]),
            category(.review, [snooze]),
        ])
    }

    public func replaceMoments(with plan: [MomentCandidate]) async {
        let center = UNUserNotificationCenter.current()
        // Permission is asked where it's clear why (onboarding, Settings), never from
        // here: a prompt out of nowhere after a save gets declined. Requests added
        // before it's given are delivered once allowed.
        let scheduled = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.momentPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: scheduled)
        for moment in plan {
            try? await center.add(Self.request(for: moment, identifier: moment.identifier))
        }
    }

    public func snooze(_ moment: MomentCandidate) async {
        try? await UNUserNotificationCenter.current().add(Self.request(for: moment, identifier: Self.snoozePrefix + moment.identifier))
    }

    public func pruneSnoozes(keeping relevant: [MomentCandidate]) async {
        let center = UNUserNotificationCenter.current()
        let kept = Set(relevant.map { Self.snoozePrefix + $0.identifier })
        let stale = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.snoozePrefix) && !kept.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: stale)
    }

    public func committedFireDates() async -> [Date] {
        let center = UNUserNotificationCenter.current()
        let delivered = await center.deliveredNotifications()
            .filter { $0.request.identifier.hasPrefix(Self.momentPrefix) || $0.request.identifier.hasPrefix(Self.snoozePrefix) }
            .map(\.date)
        let snoozed = await center.pendingNotificationRequests()
            .filter { $0.identifier.hasPrefix(Self.snoozePrefix) }
            .compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }
        return delivered + snoozed
    }

    /// Says at once that a saved product got cheaper; opening it shows the item.
    public static func notifyPriceDrop(itemID: String, title: String, body: String) async {
        await notifyNow(itemID: itemID, title: title, body: body, identifier: "pricedrop.\(itemID)")
    }

    /// Says at once that a watched product that was sold out can be bought again.
    public static func notifyBackInStock(itemID: String, title: String, body: String) async {
        await notifyNow(itemID: itemID, title: title, body: body, identifier: "backinstock.\(itemID)")
    }

    /// News of a watched product, shown at once with the price drops; opening it shows the item.
    private static func notifyNow(itemID: String, title: String, body: String, identifier: String) async {
        let moment = MomentCandidate(targetID: itemID, targetKind: .item, fireDate: Date(), reason: .priceDrop, title: title, body: body)
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = categoryID(.item)
        content.threadIdentifier = MomentCandidate.Reason.priceDrop.rawValue
        content.userInfo = MomentResponse.userInfo(for: moment)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    /// Takes the notifications already shown for these items or actions out of
    /// Notification Center (moved to the Trash): what's still to ring goes when the
    /// Moments are planned again.
    public static func removeDelivered(for ids: Set<String>) async {
        guard !ids.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        let shown = await center.deliveredNotifications()
            .filter { ($0.request.content.userInfo["targetID"] as? String).map(ids.contains) == true }
            .map(\.request.identifier)
        center.removeDeliveredNotifications(withIdentifiers: shown)
    }

    static let priceCheckPrefix = "pricecheck."

    /// Reminders to look at watched products' prices Laterwise can't read itself (Pro):
    /// these, replacing those scheduled before. None takes them all away.
    public static func replacePriceCheckReminders(with reminders: [MomentCandidate]) async {
        let center = UNUserNotificationCenter.current()
        let scheduled = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.priceCheckPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: scheduled)
        for reminder in reminders {
            try? await center.add(request(for: reminder, identifier: Self.priceCheckPrefix + reminder.targetID))
        }
    }

    static func categoryID(_ kind: MomentCandidate.TargetKind) -> String {
        "moment.\(kind.rawValue)"
    }

    static func request(for moment: MomentCandidate, identifier: String, calendar: Calendar = .current) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = moment.title
        content.body = moment.body
        content.sound = .default
        content.categoryIdentifier = categoryID(moment.targetKind)
        content.threadIdentifier = moment.reason.rawValue
        content.userInfo = MomentResponse.userInfo(for: moment)
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: moment.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }
}
#endif
