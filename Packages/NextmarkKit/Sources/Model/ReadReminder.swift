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

/// A reminder to come back to a save at a time the person picks ("tonight, to read
/// it"): an action on the item, due then. Free has one at a time; Pro, any number.
public enum ReadReminder {
    /// Open reminders Free keeps at once.
    public static let freeLimit = 1

    /// The quick choices, each the next such time after `now`.
    public enum Preset: String, CaseIterable, Sendable, Identifiable {
        case thisEvening, tomorrowMorning, tomorrowEvening, thisWeekend, nextWeek

        public var id: String { rawValue }

        /// 20:00 today; 9:00 or 20:00 tomorrow; 10:00 on the coming Saturday; 9:00 next Monday.
        /// Nil for this evening once it's gone.
        public func date(after now: Date, calendar: Calendar = .current) -> Date? {
            func at(_ hour: Int, on day: Date) -> Date? {
                calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
            }
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
            switch self {
            case .thisEvening:
                return at(20, on: now).flatMap { $0.timeIntervalSince(now) > 30 * 60 ? $0 : nil }
            case .tomorrowMorning:
                return at(9, on: tomorrow)
            case .tomorrowEvening:
                return at(20, on: tomorrow)
            case .thisWeekend:
                let saturday = calendar.nextDate(after: now, matching: DateComponents(hour: 10, weekday: 7), matchingPolicy: .nextTime)
                return saturday
            case .nextWeek:
                return calendar.nextDate(after: now, matching: DateComponents(hour: 9, weekday: 2), matchingPolicy: .nextTime)
            }
        }
    }

    /// Whether Free still has room for a reminder, as the app last counted: the share
    /// sheet can't open the library, so the app keeps this in the App Group.
    static let allowanceKey = "readReminder.canAddAnother"

    public static func canAddAnother(defaults: UserDefaults? = UserDefaults(suiteName: AppGroup.identifier)) -> Bool {
        (defaults ?? .standard).object(forKey: allowanceKey) as? Bool ?? true
    }

    public static func setCanAddAnother(_ value: Bool, defaults: UserDefaults? = UserDefaults(suiteName: AppGroup.identifier)) {
        (defaults ?? .standard).set(value, forKey: allowanceKey)
    }
}
