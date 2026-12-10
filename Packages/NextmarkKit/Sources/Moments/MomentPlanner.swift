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

/// Something that could resurface an item, group or action at a given time (PRD M1, M2).
public struct MomentCandidate: Sendable, Hashable {
    public enum Reason: String, Sendable, Hashable, CaseIterable {
        case eventStart, deadline, expiry, reservation, planDate, actionDue, weeklyReview, recap
        /// A flight, train, bus or boat leaving.
        case departure
        /// A saved product got cheaper (Pro).
        case priceDrop
        /// Time to look at a watched product's price Laterwise can't read itself (Pro).
        case priceCheck
    }

    public enum TargetKind: String, Sendable, Hashable {
        case item, group, action, review
    }

    public var targetID: String
    public var targetKind: TargetKind
    public var fireDate: Date
    public var reason: Reason
    /// Higher wins when a day is over budget.
    public var priority: Int
    public var title: String
    public var body: String
    /// When the Moment's subject passes (the event starts, the day of the deadline
    /// ends). A Moment that would fire after it isn't worth sending.
    public var latest: Date?
    /// One of several reminders the person set for the same show or trip (which
    /// time, for which leg). Set reminders keep their time through quiet hours and
    /// don't count against the daily limit: they were asked for.
    public var slot: String?

    public init(
        targetID: String,
        targetKind: TargetKind = .item,
        fireDate: Date,
        reason: Reason,
        priority: Int = 0,
        title: String = "",
        body: String = "",
        latest: Date? = nil,
        slot: String? = nil
    ) {
        self.slot = slot
        self.targetID = targetID
        self.targetKind = targetKind
        self.fireDate = fireDate
        self.reason = reason
        self.priority = priority
        self.title = title
        self.body = body
        self.latest = latest
    }

    /// Stable per target and reason, so rescheduling replaces rather than duplicates.
    public var identifier: String {
        "moment.\(reason.rawValue).\(targetID)" + (slot.map { ".\($0)" } ?? "")
    }

    /// A reminder the person set, rather than one Laterwise chose.
    public var isRequested: Bool { slot != nil }
}

public struct MomentPolicy: Sendable, Equatable {
    public var maxPerDay: Int
    /// Hours in the user's calendar; quiet hours may wrap past midnight.
    public var quietHoursStart: Int
    public var quietHoursEnd: Int
    /// Minutes past those hours (quiet from 22:30 until 7:15).
    public var quietStartMinute: Int
    public var quietEndMinute: Int
    /// iOS keeps at most 64 pending local notifications per app; leave headroom.
    public var maxPending: Int

    public init(
        maxPerDay: Int = 3, quietHoursStart: Int = 22, quietHoursEnd: Int = 8, quietStartMinute: Int = 0, quietEndMinute: Int = 0,
        maxPending: Int = 40
    ) {
        self.maxPerDay = maxPerDay
        self.quietHoursStart = quietHoursStart
        self.quietHoursEnd = quietHoursEnd
        self.quietStartMinute = quietStartMinute
        self.quietEndMinute = quietEndMinute
        self.maxPending = maxPending
    }
}

/// Decides which Moments to schedule (Docs/architecture.md §8). Pure and
/// deterministic: same candidates, clock and calendar give the same plan.
public struct MomentPlanner: Sendable {
    public var policy: MomentPolicy
    public var calendar: Calendar

    public init(policy: MomentPolicy = MomentPolicy(), calendar: Calendar = .current) {
        self.policy = policy
        self.calendar = calendar
    }

    /// - Parameter committed: When Moments already delivered, and snoozed ones still
    ///   waiting, fire. They use up their day's budget.
    public func plan(_ candidates: [MomentCandidate], now: Date, committed: [Date] = []) -> [MomentCandidate] {
        let upcoming = candidates
            .filter { $0.fireDate > now }
            .compactMap { candidate -> MomentCandidate? in
                guard !candidate.isRequested else { return candidate }
                var moved = candidate
                moved.fireDate = outsideQuietHours(candidate.fireDate)
                // Quiet hours never push a Moment past what it's about.
                if let latest = candidate.latest, moved.fireDate >= latest { return nil }
                return moved
            }
        let used = Dictionary(grouping: committed) { calendar.startOfDay(for: $0) }.mapValues(\.count)
        let requested = upcoming.filter(\.isRequested)
        let byDay = Dictionary(grouping: upcoming.filter { !$0.isRequested }) { calendar.startOfDay(for: $0.fireDate) }
        let withinBudget = requested + byDay.flatMap { day, moments in
            moments.sorted { lhs, rhs in
                lhs.priority != rhs.priority ? lhs.priority > rhs.priority : lhs.fireDate < rhs.fireDate
            }
            .prefix(max(0, policy.maxPerDay - used[day, default: 0]))
        }
        return Array(
            withinBudget
                .sorted { $0.fireDate != $1.fireDate ? $0.fireDate < $1.fireDate : $0.targetID < $1.targetID }
                .prefix(policy.maxPending)
        )
    }

    /// Moves a date that falls in quiet hours to the end of them.
    func outsideQuietHours(_ date: Date) -> Date {
        // In minutes of the day.
        let start = policy.quietHoursStart * 60 + policy.quietStartMinute
        let end = policy.quietHoursEnd * 60 + policy.quietEndMinute
        guard start != end else { return date }
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let time = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let wraps = start > end
        let isQuiet = wraps ? (time >= start || time < end) : (time >= start && time < end)
        guard isQuiet else { return date }
        var day = calendar.startOfDay(for: date)
        if wraps && time >= start, let next = calendar.date(byAdding: .day, value: 1, to: day) {
            day = next
        }
        return calendar.date(bySettingHour: policy.quietHoursEnd, minute: policy.quietEndMinute, second: 0, of: day) ?? date
    }
}
